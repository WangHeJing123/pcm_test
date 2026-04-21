// company name: SCMI
// description: Full System AXI Stream Test (PS -> BRAM -> DMA -> PCM -> DMA -> BRAM -> PS)
// --------------------------------------------------------------------------

// plan 1 读卡死，卡在第二个while(!rx_done)
//        初步猜测，曾经代码是OK的，因为先启动一次dma后，挂起三次pcm读操作
//        此时pcm把数据全放到pcm_ctrl上的fifo里，所以可以读出
//        但是现在胡工修改了verilog逻辑，原本是先指令后挂起数据中间有等待，现在无等待，可能是导致dma读卡死的重要原因，后续需确认！！！
// plan 2 pcm中断

#include <stdio.h>
#include "xil_printf.h"
#include "xil_io.h"
#include "xil_cache.h"
#include "xparameters.h"
#include "xaxidma.h"
#include "sleep.h"
#include "xscugic.h"
#include "xil_exception.h"
// ==========================================================================
// 硬件地址与测试参数定义
// ==========================================================================
#define BRAM_BASEADDR_WRITE 0xA0000000 // BRAM前16kb地址空间
#define BRAM_BASEADDR_READ 0xA0004000  // BRAM后16kb地址空间
#define DMA_BASEADDR 0x80001000
#define PCM_BASEADDR 0x80000000 // AXI Lite 接口基地址

#define TRANSFER_LEN 4608          // 单位步进4.5KB传输字节数
#define TRANSFER_LEN_INIT 4608 * 2 // 初始化传输总字节数

#define TX_BUFFER_BASE BRAM_BASEADDR_WRITE // 前 16KB写空间：PS写入，准备发给 PCM
#define RX_BUFFER_BASE BRAM_BASEADDR_READ  // 后 16KB读空间：存放从 PCM 读回的数据

#define TEST_WORDS (TRANSFER_LEN_INIT / 4) // 1152 * 2 个 32-bit 测试词

#define TEST_PATTERN_BASE 0x55AAAAAA

// ==========================================================================
// 提取自寄存器表格的 PCM 硬件参数
// ==========================================================================
#define PCM_CMD_WRITE 0x00000114 // 写操作 (接收 DMA 数据)
#define PCM_CMD_READ 0x00000104  // 读操作 (发送数据给 DMA)

#define PCM_TEST_ADDR 0x00000000 // PCM 内部测试起始地址

// ==========================================================================
// PCM 寄存器映射 (根据 RTL slv_reg5, 6, 7)
// ==========================================================================
#define PCM_REG_ADDR 0x14 // slv_reg5: sys_addr[28:0]
#define PCM_REG_LEN 0x18  // slv_reg6: sys_len[28:0]
#define PCM_REG_CMD 0x1C  // slv_reg7: [7:0]=sys_cmd, [8]=axi_cmd_vld

// ==========================================================================
// AXI DMA (Simple Mode) 寄存器偏移
// ==========================================================================
#define S2MM_SR_OFFSET 0x34

// ==========================================================================
// AXI DMA (Simple Mode) 中断
// ==========================================================================
#define DMA_DEV_ID XPAR_AXIDMA_0_DEVICE_ID
#define RX_INTR_ID XPAR_FABRIC_AXIDMA_0_S2MM_INTROUT_VEC_ID
#define TX_INTR_ID XPAR_FABRIC_AXIDMA_0_MM2S_INTROUT_VEC_ID
#define INTC_DEVICE_ID XPAR_SCUGIC_SINGLE_DEVICE_ID
#define RESET_TIMEOUT_COUNTER 10000 // 复位时间

/************************** Function Prototypes ******************************/
static int setup_intr_system(XScuGic *int_ins_ptr, XAxiDma *axidma_ptr, u16 tx_intr_id, u16 rx_intr_id);
static void disable_intr_system(XScuGic *int_ins_ptr, u16 tx_intr_id, u16 rx_intr_id);
static void tx_intr_handler(void *callback);
static void rx_intr_handler(void *callback);

// ==========================================================================
// 全局变量
// ==========================================================================
XAxiDma AxiDma;       // DMA 实例对象
static XScuGic intc;  // 中断控制器的实例
volatile int tx_done; // 发送完成标志
volatile int rx_done; // 接收完成标志
volatile int error;   // 传输出错标志

/************************** Function Definitions *****************************/
void delay(int cnt)
{
    int k;
    volatile uint64_t temp;
    for (k = 0; k < cnt; k++)
    {
        temp = Xil_In32(PCM_BASEADDR);
    }
}

// 毫秒级延时函数
void delay_ms(u32 ms)
{
    usleep(ms * 1000);
}

// 微秒级延时函数
void delay_us(u32 us)
{
    usleep(us);
}

// DMA初始化函数
int Status;
XAxiDma_Config *Config;
void DMA_Init()
{
    // ==========================================
    // 步骤 0: 初始化 DMA 对象
    // ==========================================
    Config = XAxiDma_LookupConfig(DMA_DEV_ID);
    if (!Config)
    {
        xil_printf("No config found for DMA\r\n");
        return XST_FAILURE;
    }

    // 初始化DMA引擎
    Status = XAxiDma_CfgInitialize(&AxiDma, Config);
    if (Status != XST_SUCCESS)
    {
        xil_printf("DMA Initialization failed %d\r\n", Status);
        return XST_FAILURE;
    }

    // 建立中断系统
    Status = setup_intr_system(&intc, &AxiDma, TX_INTR_ID, RX_INTR_ID);
    if (Status != XST_SUCCESS)
    {
        xil_printf("Failed intr setup\r\n");
        return XST_FAILURE;
    }
}

// 写同一批数据多次(bram分配的空间不够)
void pcm_Continuous_write(int count)
{
    int n;
    for (n = 0; n < count; n++)
    {
        tx_done = 0;
        // TX_BUFFER_BASE,TRANSFER_LEN
        Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)TX_BUFFER_BASE, TRANSFER_LEN, XAXIDMA_DMA_TO_DEVICE);
        if (Status != XST_SUCCESS)
        {
            xil_printf("XAxiDma_SimpleTransfer(MM2S) failed! %d\r\n", Status);
            return XST_FAILURE;
        }

        // 配置 PCM 准备接收数据 (Write Command) 发送数据，--写pcm基地址修改
        Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144 * (n + 2));
        Xil_Out32(PCM_BASEADDR + PCM_REG_LEN, 144); // 144 个 32-bit 字 = 576 字节
        Xil_Out32(PCM_BASEADDR + PCM_REG_CMD, PCM_CMD_WRITE);

        // DMA传输完成
        while (!tx_done)
            ;
        xil_printf("INFO: DMA Tx complete %d!\r\n", n);

        delay_us(21);
    }
}

void pcm_Continuous_read(int count)
{
    int n;
    for (n = 0; n < count; n++)
    {
        rx_done = 0;

        // TX_BUFFER_BASE,TRANSFER_LEN
        Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)RX_BUFFER_BASE, TRANSFER_LEN, XAXIDMA_DEVICE_TO_DMA);
        if (Status != XST_SUCCESS)
        {
            xil_printf("XAxiDma_SimpleTransfer(S2MM) failed1! %d\r\n", Status);
            return XST_FAILURE;
        }

        Xil_DCacheFlushRange((INTPTR)RX_BUFFER_BASE, TRANSFER_LEN_INIT);

        // 下达指令给发送端 PCM 吐出数据 (Read Command)，--读pcm基地址修改
        Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144 * n);
        Xil_Out32(PCM_BASEADDR + PCM_REG_LEN, 144);
        Xil_Out32(PCM_BASEADDR + PCM_REG_CMD, PCM_CMD_READ);

        while (!rx_done)
            ;
        xil_printf("INFO: DMA Rx complete %d!\r\n", n);
    }
}

int main()
{
    int error_count = 0;
    u32 tx_status, rx_status;
    int i = 0;

    xil_printf("\r\n========================================\r\n");
    xil_printf("  Full System Test with XAxiDma Driver\r\n");
    xil_printf("  (Polling Mode - No Interrupts)\r\n");
    xil_printf("========================================\r\n");

    // 初始化标志信号
    tx_done = 0;
    rx_done = 0;
    error = 0;

    // ==========================================
    // 步骤 0: DMA 初始化
    // ==========================================
    DMA_Init();

    // ==========================================
    // 步骤 1: 格式化 BRAM (总共 18KB: 前 9KB TX + 后 9KB RX)
    // ==========================================
    xil_printf("INFO: Formatting TX & RX BRAM buffers...\r\n");
    xil_printf("INFO: TX_BUFFER_BASE = 0x%08X \r\n", TX_BUFFER_BASE);
    xil_printf("INFO: RX_BUFFER_BASE = 0x%08X \r\n", RX_BUFFER_BASE);

    for (int i = 0; i < TEST_WORDS; i++)
    {
        Xil_Out32(TX_BUFFER_BASE + (i * 4), TEST_PATTERN_BASE + i);
        Xil_Out32(RX_BUFFER_BASE + (i * 4), 0x00000000);
    }

    // ==========================================
    // 步骤 2: 阶段一 -> BRAM 写入 PCM
    // ==========================================
    xil_printf("INFO: Phase 1 - Writing Data to PCM...\r\n");

    // 2.1 使用稳定的 API 启动上游 DMA 发送 (MM2S)
    Xil_DCacheFlushRange((INTPTR)TX_BUFFER_BASE, TRANSFER_LEN_INIT);

    // 2.2 DMA写
    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)TX_BUFFER_BASE, TRANSFER_LEN_INIT, XAXIDMA_DMA_TO_DEVICE);
    if (Status != XST_SUCCESS)
    {
        xil_printf("XAxiDma_SimpleTransfer(MM2S) failed! %d\r\n", Status);
        return XST_FAILURE;
    }

    // 2.5 DMA传输完成
    while (!tx_done)
        ;
    tx_done = 0;

    // 2.3 配置 PCM 准备接收数据 (Write Command) 发送第一份4.5kb数据
    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR);
    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN, 144); // 144 个 32-bit 字 = 576 字节
    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD, PCM_CMD_WRITE);

    xil_printf("INFO: DMA Tx complete!\r\n");

    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144);
    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN, 144); // 144 个 32-bit 字 = 576 字节
    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD, PCM_CMD_WRITE);

    delay_us(20);

    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)TX_BUFFER_BASE + TRANSFER_LEN * 2, TRANSFER_LEN, XAXIDMA_DMA_TO_DEVICE);
    if (Status != XST_SUCCESS)
    {
        xil_printf("XAxiDma_SimpleTransfer(MM2S) failed! %d\r\n", Status);
        return XST_FAILURE;
    }
    while (!tx_done)
        ;
    tx_done = 0;
    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144);
    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN, 144); // 144 个 32-bit 字 = 576 字节
    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD, PCM_CMD_WRITE);

    delay_us(20);
    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)TX_BUFFER_BASE + TRANSFER_LEN * 3, TRANSFER_LEN, XAXIDMA_DMA_TO_DEVICE);
    if (Status != XST_SUCCESS)
    {
        xil_printf("XAxiDma_SimpleTransfer(MM2S) failed! %d\r\n", Status);
        return XST_FAILURE;
    }
    while (!tx_done)
        ;
    tx_done = 0;
    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144);
    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN, 144); // 144 个 32-bit 字 = 576 字节
    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD, PCM_CMD_WRITE);

    delay_us(20);
    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)TX_BUFFER_BASE + TRANSFER_LEN * 4, TRANSFER_LEN, XAXIDMA_DMA_TO_DEVICE);
    if (Status != XST_SUCCESS)
    {
        xil_printf("XAxiDma_SimpleTransfer(MM2S) failed! %d\r\n", Status);
        return XST_FAILURE;
    }
    while (!tx_done)
        ;
    tx_done = 0;

    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144);
    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN, 144); // 144 个 32-bit 字 = 576 字节
    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD, PCM_CMD_WRITE);

    // ==========================================
    // 步骤 3: 阶段二 -> PCM 读出到 BRAM
    // ==========================================

    xil_printf("INFO: Phase 2 - Reading Data from PCM...\r\n");
    // // 3.1 优先使用 API 启动接收端 DMA 接收 (S2MM)
    // for(n =0 ; n < 5; n ++){
    // 	rx_done = 0;
    //     error = 0;

    //     Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)RX_BUFFER_BASE + n*TRANSFER_LEN, TRANSFER_LEN, XAXIDMA_DEVICE_TO_DMA);
    //     if (Status != XST_SUCCESS) {
    //         xil_printf("XAxiDma_SimpleTransfer(S2MM) failed1! %d\r\n", Status);
    //         return XST_FAILURE;
    //     }

    //     Xil_DCacheFlushRange((INTPTR)RX_BUFFER_BASE, TRANSFER_LEN_INIT);

    //     // 3.2 下达指令给发送端 PCM 吐出数据 (Read Command)
    //     Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144 * n);
    //     Xil_Out32(PCM_BASEADDR + PCM_REG_LEN,  144);  // 144 个 32-bit 字 = 576 字节
    //     Xil_Out32(PCM_BASEADDR + PCM_REG_CMD,  PCM_CMD_READ);

    //     while (!rx_done);
    //     xil_printf("INFO: DMA Rx complete %d!\r\n",n);
    // }
    // 第1次读pcm
    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR);
    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN, 144); // 144 个 32-bit 字 = 576 字节
    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD, PCM_CMD_READ);
    // 挂起第2次读指令，将数据放到fifo
    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144);
    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN, 144); // 144 个 32-bit 字 = 576 字节
    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD, PCM_CMD_READ);

    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144);
    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN, 144); // 144 个 32-bit 字 = 576 字节
    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD, PCM_CMD_READ);

    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)RX_BUFFER_BASE, TRANSFER_LEN * 2, XAXIDMA_DEVICE_TO_DMA);
    if (Status != XST_SUCCESS)
    {
        xil_printf("XAxiDma_SimpleTransfer(S2MM) failed1! %d\r\n", Status);
        return XST_FAILURE;
    }

    while (!rx_done)
        ;
    rx_done = 0;

    //    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144 );
    //    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN,  144);  // 144 个 32-bit 字 = 576 字节
    //    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD,  PCM_CMD_READ);

    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)RX_BUFFER_BASE + TRANSFER_LEN, TRANSFER_LEN, XAXIDMA_DEVICE_TO_DMA);
    if (Status != XST_SUCCESS)
    {
        xil_printf("XAxiDma_SimpleTransfer(S2MM) failed2! %d\r\n", Status);
        return XST_FAILURE;
    }

    while (!rx_done)
        ;
    rx_done = 0;
    xil_printf("INFO: DMA Rx complete2!\r\n");

    // 第3次读pcm
    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)RX_BUFFER_BASE + TRANSFER_LEN * 2, TRANSFER_LEN, XAXIDMA_DEVICE_TO_DMA);
    if (Status != XST_SUCCESS)
    {
        xil_printf("XAxiDma_SimpleTransfer(S2MM) failed3! %d\r\n", Status);
        return XST_FAILURE;
    }

    while (!rx_done)
        ;
    rx_done = 0;
    xil_printf("INFO: DMA Rx complete3!\r\n");

    // ==========================================
    // 步骤 4: 校验数据并打印前 100 个数据
    // ==========================================
    xil_printf("\r\nINFO: Verifying RX BRAM Data...\r\n");
    Xil_DCacheInvalidateRange((INTPTR)RX_BUFFER_BASE, TRANSFER_LEN);

    // 打印 TX BRAM 写入的数据 (前 100 个字)
    xil_printf("\r\n========== TX BRAM Written Data (First 100 words) ==========\r\n");
    for (int i = 0; i < 100; i++)
    {
        u32 tx_data = Xil_In32(TX_BUFFER_BASE + (i * 4));
        xil_printf("TX[0x%04X] = 0x%08X\r\n", (i * 4), tx_data);
    }

    // 打印 RX BRAM 接收的数据 (前 100 个字)
    xil_printf("\r\n========== RX BRAM Received Data (First 100 words) ==========\r\n");
    for (int i = 0; i < 100; i++)
    {
        u32 expected = TEST_PATTERN_BASE + i;
        u32 read_data = Xil_In32(RX_BUFFER_BASE + (i * 4));

        if (read_data != expected)
        {
            error_count++;
            xil_printf("RX[0x%04X] = 0x%08X (Expected: 0x%08X) [MISMATCH]\r\n",
                       (i * 4), read_data, expected);
        }
        else
        {
            xil_printf("RX[0x%04X] = 0x%08X [OK]\r\n", (i * 4), read_data);
        }
    }

    // 统计全部数据的错误
    xil_printf("\r\n========== Full Data Verification (All 1152 words) ==========\r\n");
    error_count = 0;
    for (int i = 0; i < TEST_WORDS; i++)
    {
        u32 expected = TEST_PATTERN_BASE + i;
        u32 read_data = Xil_In32(RX_BUFFER_BASE + (i * 4));

        if (read_data != expected)
        {
            error_count++;
        }
    }

    // ==========================================
    // 步骤 5: 打印结果
    // ==========================================
    xil_printf("\r\n----------------------------------------\r\n");
    if (error_count == 0)
    {
        xil_printf("RESULT: [ PASS ] Full Path Test Successful!\r\n");
        for (int i = 0; i < 4; i++)
        {
            xil_printf("  Addr 0x%08X -> Data: 0x%08X\r\n",
                       RX_BUFFER_BASE + (i * 4), Xil_In32(RX_BUFFER_BASE + (i * 4)));
        }
    }
    else
    {
        xil_printf("RESULT: [ FAIL ] Data mismatch! %d errors out of %d words.\r\n", error_count, TEST_WORDS);
    }
    xil_printf("========================================\r\n");

    return 0;
}

/************************** DMA IRQ *****************************/
// DMA TX中断处理函数
static void tx_intr_handler(void *callback)
{
    int timeout;
    u32 irq_status;
    XAxiDma *axidma_inst = (XAxiDma *)callback;

    // 读取待处理的中断
    irq_status = XAxiDma_IntrGetIrq(axidma_inst, XAXIDMA_DMA_TO_DEVICE);
    // 确认待处理的中断
    XAxiDma_IntrAckIrq(axidma_inst, irq_status, XAXIDMA_DMA_TO_DEVICE);

    // Tx出错
    if ((irq_status & XAXIDMA_IRQ_ERROR_MASK))
    {
        error = 1;
        xil_printf("!!! S2MM DMA Error IRQ Status: 0x%08X !!!\r\n", irq_status);
        XAxiDma_Reset(axidma_inst);
        timeout = RESET_TIMEOUT_COUNTER;
        while (timeout)
        {
            if (XAxiDma_ResetIsDone(axidma_inst))
                break;
            timeout -= 1;
        }
        return;
    }

    // Tx完成
    if ((irq_status & XAXIDMA_IRQ_IOC_MASK))
        tx_done = 1;
}

// DMA RX中断处理函数
static void rx_intr_handler(void *callback)
{
    u32 irq_status;
    int timeout;
    XAxiDma *axidma_inst = (XAxiDma *)callback;

    irq_status = XAxiDma_IntrGetIrq(axidma_inst, XAXIDMA_DEVICE_TO_DMA);
    XAxiDma_IntrAckIrq(axidma_inst, irq_status, XAXIDMA_DEVICE_TO_DMA);

    // Rx出错
    if ((irq_status & XAXIDMA_IRQ_ERROR_MASK))
    {
        error = 1;
        xil_printf("!!! S2MM DMA ERROR IRQ: 0x%08X !!!\r\n", irq_status);
        XAxiDma_Reset(axidma_inst);
        timeout = RESET_TIMEOUT_COUNTER;
        while (timeout)
        {
            if (XAxiDma_ResetIsDone(axidma_inst))
                break;
            timeout -= 1;
        }
        return;
    }
    // Rx完成
    if ((irq_status & XAXIDMA_IRQ_IOC_MASK))
        rx_done = 1;
}

// 建立DMA中断系统
//  @param int_ins_ptr是指向XScuGic实例的指针
//  @param AxiDmaPtr是指向DMA引擎实例的指针
//  @param tx_intr_id是TX通道中断ID
//  @param rx_intr_id是RX通道中断ID
//  @return：成功返回XST_SUCCESS，否则返回XST_FAILURE
static int setup_intr_system(XScuGic *int_ins_ptr, XAxiDma *axidma_ptr, u16 tx_intr_id, u16 rx_intr_id)
{
    int status;
    XScuGic_Config *intc_config;

    // 初始化中断控制器驱动
    intc_config = XScuGic_LookupConfig(INTC_DEVICE_ID);
    if (NULL == intc_config)
    {
        return XST_FAILURE;
    }
    status = XScuGic_CfgInitialize(int_ins_ptr, intc_config,
                                   intc_config->CpuBaseAddress);
    if (status != XST_SUCCESS)
    {
        return XST_FAILURE;
    }

    // 设置优先级和触发类型
    XScuGic_SetPriorityTriggerType(int_ins_ptr, tx_intr_id, 0xA0, 0x3);
    XScuGic_SetPriorityTriggerType(int_ins_ptr, rx_intr_id, 0xA0, 0x3);

    // 为中断设置中断处理函数
    status = XScuGic_Connect(int_ins_ptr, tx_intr_id,
                             (Xil_InterruptHandler)tx_intr_handler, axidma_ptr);
    if (status != XST_SUCCESS)
    {
        return status;
    }

    status = XScuGic_Connect(int_ins_ptr, rx_intr_id,
                             (Xil_InterruptHandler)rx_intr_handler, axidma_ptr);
    if (status != XST_SUCCESS)
    {
        return status;
    }

    XScuGic_Enable(int_ins_ptr, tx_intr_id);
    XScuGic_Enable(int_ins_ptr, rx_intr_id);

    // 启用来自硬件的中断
    Xil_ExceptionInit();
    Xil_ExceptionRegisterHandler(XIL_EXCEPTION_ID_INT,
                                 (Xil_ExceptionHandler)XScuGic_InterruptHandler,
                                 (void *)int_ins_ptr);
    Xil_ExceptionEnable();

    // 使能DMA中断
    XAxiDma_IntrEnable(&AxiDma, XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DMA_TO_DEVICE);
    XAxiDma_IntrEnable(&AxiDma, XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DEVICE_TO_DMA);

    return XST_SUCCESS;
}

// 此函数禁用DMA引擎的中断
static void disable_intr_system(XScuGic *int_ins_ptr, u16 tx_intr_id, u16 rx_intr_id)
{
    XScuGic_Disconnect(int_ins_ptr, tx_intr_id);
    XScuGic_Disconnect(int_ins_ptr, rx_intr_id);
}

// 读模板
//  //第2次读pcm
//  Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)RX_BUFFER_BASE + TRANSFER_LEN, TRANSFER_LEN, XAXIDMA_DEVICE_TO_DMA);
//  if (Status != XST_SUCCESS) {
//      xil_printf("XAxiDma_SimpleTransfer(S2MM) failed2! %d\r\n", Status);
//      return XST_FAILURE;
//  }
//  Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144);
//  Xil_Out32(PCM_BASEADDR + PCM_REG_LEN,  144);  // 144 个 32-bit 字 = 576 字节
//  Xil_Out32(PCM_BASEADDR + PCM_REG_CMD,  PCM_CMD_READ);

/***************************** Include Files *********************************/

#include "xaxidma.h"
#include "xparameters.h"
#include "xil_exception.h"
#include "xscugic.h"

/************************** Constant Definitions *****************************/

#define DMA_DEV_ID XPAR_AXIDMA_0_DEVICE_ID
#define RX_INTR_ID XPAR_FABRIC_AXIDMA_0_S2MM_INTROUT_VEC_ID
#define TX_INTR_ID XPAR_FABRIC_AXIDMA_0_MM2S_INTROUT_VEC_ID
#define INTC_DEVICE_ID XPAR_SCUGIC_SINGLE_DEVICE_ID
#define DDR_BASE_ADDR XPAR_PS7_DDR_0_S_AXI_BASEADDR // 0x00100000
#define MEM_BASE_ADDR (DDR_BASE_ADDR + 0x1000000)   // 0x01100000
#define TX_BUFFER_BASE (MEM_BASE_ADDR + 0x00100000) // 0x01200000
#define RX_BUFFER_BASE (MEM_BASE_ADDR + 0x00300000) // 0x01400000
#define RESET_TIMEOUT_COUNTER 10000                 // 复位时间
#define TEST_START_VALUE 0x0                        // 测试起始值
#define MAX_PKT_LEN 0x100                           // 发送包长度

/************************** Function Prototypes ******************************/

static int check_data(int length, u8 start_value);
static void tx_intr_handler(void *callback);
static void rx_intr_handler(void *callback);
static int setup_intr_system(XScuGic *int_ins_ptr, XAxiDma *axidma_ptr,
                             u16 tx_intr_id, u16 rx_intr_id);
static void disable_intr_system(XScuGic *int_ins_ptr, u16 tx_intr_id,
                                u16 rx_intr_id);

/************************** Variable Definitions *****************************/

static XAxiDma axidma; // XAxiDma实例
static XScuGic intc;   // 中断控制器的实例
volatile int tx_done;  // 发送完成标志
volatile int rx_done;  // 接收完成标志
volatile int error;    // 传输出错标志

/************************** Function Definitions *****************************/

int main(void)
{
    int i;
    int status;
    u8 value;
    u8 *tx_buffer_ptr;
    u8 *rx_buffer_ptr;
    XAxiDma_Config *config;

    tx_buffer_ptr = (u8 *)TX_BUFFER_BASE;
    rx_buffer_ptr = (u8 *)RX_BUFFER_BASE;

    xil_printf("\r\n--- Entering main() --- \r\n");

    config = XAxiDma_LookupConfig(DMA_DEV_ID);
    if (!config)
    {
        xil_printf("No config found for %d\r\n", DMA_DEV_ID);
        return XST_FAILURE;
    }

    // 初始化DMA引擎
    status = XAxiDma_CfgInitialize(&axidma, config);
    if (status != XST_SUCCESS)
    {
        xil_printf("Initialization failed %d\r\n", status);
        return XST_FAILURE;
    }

    if (XAxiDma_HasSg(&axidma))
    {
        xil_printf("Device configured as SG mode \r\n");
        return XST_FAILURE;
    }

    // 建立中断系统
    status = setup_intr_system(&intc, &axidma, TX_INTR_ID, RX_INTR_ID);
    if (status != XST_SUCCESS)
    {
        xil_printf("Failed intr setup\r\n");
        return XST_FAILURE;
    }

    // 初始化标志信号
    tx_done = 0;
    rx_done = 0;
    error = 0;

    value = TEST_START_VALUE;
    for (i = 0; i < MAX_PKT_LEN; i++)
    {
        tx_buffer_ptr[i] = value; // 修复了原先的指针赋值错误
        value = (value + 1) & 0xFF;
    }

    Xil_DCacheFlushRange((UINTPTR)tx_buffer_ptr, MAX_PKT_LEN); // 刷新Data Cache

    // 传送数据
    status = XAxiDma_SimpleTransfer(&axidma, (UINTPTR)tx_buffer_ptr,
                                    MAX_PKT_LEN, XAXIDMA_DMA_TO_DEVICE);
    if (status != XST_SUCCESS)
    {
        return XST_FAILURE;
    }

    status = XAxiDma_SimpleTransfer(&axidma, (UINTPTR)rx_buffer_ptr,
                                    MAX_PKT_LEN, XAXIDMA_DEVICE_TO_DMA);
    if (status != XST_SUCCESS)
    {
        return XST_FAILURE;
    }

    Xil_DCacheFlushRange((UINTPTR)rx_buffer_ptr, MAX_PKT_LEN); // 刷新Data Cache

    while (!tx_done && !rx_done && !error)
    {
        // 等待传输完成
    }

    // 传输出错
    if (error)
    {
        xil_printf("Failed test transmit%s done, "
                   "receive%s done\r\n",
                   tx_done ? "" : " not",
                   rx_done ? "" : " not");
        goto Done;
    }

    // 传输完成，检查数据是否正确
    status = check_data(MAX_PKT_LEN, TEST_START_VALUE);
    if (status != XST_SUCCESS)
    {
        xil_printf("Data check failed\r\n");
        goto Done;
    }

    xil_printf("Successfully ran AXI DMA Loop\r\n");
    disable_intr_system(&intc, TX_INTR_ID, RX_INTR_ID);

Done:
    xil_printf("--- Exiting main() --- \r\n");
    return XST_SUCCESS;
}
// 检查数据缓冲区
static int check_data(int length, u8 start_value)
{
    u8 value;
    u8 *rx_packet;
    int i = 0;

    value = start_value;
    rx_packet = (u8 *)RX_BUFFER_BASE;

    for (i = 0; i < length; i++)
    {
        if (rx_packet[i] != value)
        {
            xil_printf("Data error %d: %x/%x\r\n", i, rx_packet[i], value);
            return XST_FAILURE;
        }
        value = (value + 1) & 0xFF;
    }

    return XST_SUCCESS;
}

// DMA TX中断处理函数
static void tx_intr_handler(void *callback)
{
    int timeout;
    u32 irq_status;
    XAxiDma *axidma_inst = (XAxiDma *)callback;

    // 读取待处理的中断
    irq_status = XAxiDma_IntrGetIrq(axidma_inst, XAXIDMA_DMA_TO_DEVICE);
    // 确认待处理的中断
    XAxiDma_IntrAckIrq(axidma_inst, irq_status, XAXIDMA_DMA_TO_DEVICE);

    // Tx出错
    if ((irq_status & XAXIDMA_IRQ_ERROR_MASK))
    {
        error = 1;
        XAxiDma_Reset(axidma_inst);
        timeout = RESET_TIMEOUT_COUNTER;
        while (timeout)
        {
            if (XAxiDma_ResetIsDone(axidma_inst))
            {
                break;
            }
            timeout -= 1;
        }
        return;
    }

    // Tx完成
    if ((irq_status & XAXIDMA_IRQ_IOC_MASK))
    {
        tx_done = 1;
    }
}

// DMA RX中断处理函数
static void rx_intr_handler(void *callback)
{
    u32 irq_status;
    int timeout;
    XAxiDma *axidma_inst = (XAxiDma *)callback;

    irq_status = XAxiDma_IntrGetIrq(axidma_inst, XAXIDMA_DEVICE_TO_DMA);
    XAxiDma_IntrAckIrq(axidma_inst, irq_status, XAXIDMA_DEVICE_TO_DMA);

    // Rx出错
    if ((irq_status & XAXIDMA_IRQ_ERROR_MASK))
    {
        error = 1;
        XAxiDma_Reset(axidma_inst);
        timeout = RESET_TIMEOUT_COUNTER;
        while (timeout)
        {
            if (XAxiDma_ResetIsDone(axidma_inst))
            {
                break;
            }
            timeout -= 1;
        }
        return;
    }

    // Rx完成
    if ((irq_status & XAXIDMA_IRQ_IOC_MASK))
    {
        rx_done = 1;
    }
}

// 建立DMA中断系统
// @param int_ins_ptr是指向XScuGic实例的指针
// @param AxiDmaPtr是指向DMA引擎实例的指针
// @param tx_intr_id是TX通道中断ID
// @param rx_intr_id是RX通道中断ID
// @return：成功返回XST_SUCCESS，否则返回XST_FAILURE
static int setup_intr_system(XScuGic *int_ins_ptr, XAxiDma *axidma_ptr,
                             u16 tx_intr_id, u16 rx_intr_id)
{
    int status;
    XScuGic_Config *intc_config;

    // 初始化中断控制器驱动
    intc_config = XScuGic_LookupConfig(INTC_DEVICE_ID);
    if (NULL == intc_config)
    {
        return XST_FAILURE;
    }

    status = XScuGic_CfgInitialize(int_ins_ptr, intc_config,
                                   intc_config->CpuBaseAddress);
    if (status != XST_SUCCESS)
    {
        return XST_FAILURE;
    }

    // 设置优先级和触发类型
    XScuGic_SetPriorityTriggerType(int_ins_ptr, tx_intr_id, 0xA0, 0x3);
    XScuGic_SetPriorityTriggerType(int_ins_ptr, rx_intr_id, 0xA0, 0x3);

    // 为中断设置中断处理函数
    status = XScuGic_Connect(int_ins_ptr, tx_intr_id,
                             (Xil_InterruptHandler)tx_intr_handler, axidma_ptr);
    if (status != XST_SUCCESS)
    {
        return status;
    }

    status = XScuGic_Connect(int_ins_ptr, rx_intr_id,
                             (Xil_InterruptHandler)rx_intr_handler, axidma_ptr);
    if (status != XST_SUCCESS)
    {
        return status;
    }

    XScuGic_Enable(int_ins_ptr, tx_intr_id);
    XScuGic_Enable(int_ins_ptr, rx_intr_id);

    // 启用来自硬件的中断
    Xil_ExceptionInit();
    Xil_ExceptionRegisterHandler(XIL_EXCEPTION_ID_INT,
                                 (Xil_ExceptionHandler)XScuGic_InterruptHandler,
                                 (void *)int_ins_ptr);
    Xil_ExceptionEnable();

    // 使能DMA中断
    XAxiDma_IntrEnable(&axidma, XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DMA_TO_DEVICE);
    XAxiDma_IntrEnable(&axidma, XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DEVICE_TO_DMA);

    return XST_SUCCESS;
}

// 此函数禁用DMA引擎的中断
static void disable_intr_system(XScuGic *int_ins_ptr, u16 tx_intr_id,
                                u16 rx_intr_id)
{
    XScuGic_Disconnect(int_ins_ptr, tx_intr_id);
    XScuGic_Disconnect(int_ins_ptr, rx_intr_id);
}