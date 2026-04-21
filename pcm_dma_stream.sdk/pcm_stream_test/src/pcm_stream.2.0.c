//// company name: SCMI
//// description: Full System AXI Stream Test (PS -> BRAM -> DMA -> PCM -> DMA -> BRAM -> PS)
//// --------------------------------------------------------------------------
////???PCM中断还未使用
////???搞清楚地址对应关系是否正确
////???check_data这个函数目前没用到；后续是否有用
//
////plan 1 上板测试dma—stream是否有数据流
////plan 2 ai对比正点原子代码与本份代码区别是否有改动错误
//#include <stdio.h>
//#include "xil_printf.h"
//#include "xil_io.h"
//#include "xil_cache.h"
//#include "xparameters.h"
//#include "xaxidma.h"
//#include "sleep.h"
//#include "xscugic.h"
//#include "xil_exception.h"
//// ==========================================================================
//// 硬件地址与测试参数定义
//// ==========================================================================
//#define BRAM_BASEADDR_WRITE   0xA0000000        //BRAM前16kb地址空间
//#define BRAM_BASEADDR_READ    0xA0004000        //BRAM后16kb地址空间
//#define DMA_BASEADDR    0x80001000
//#define PCM_BASEADDR    0x80000000 // AXI Lite 接口基地址
//
//#define TRANSFER_LEN    4608                     // 单位步进4.5KB传输字节数
//#define TRANSFER_LEN_INIT    4608 * 2               // 初始化传输总字节数
//
//#define TX_BUFFER_BASE  BRAM_BASEADDR_WRITE  // 前 16KB写空间：PS写入，准备发给 PCM
//#define RX_BUFFER_BASE  BRAM_BASEADDR_READ   // 后 16KB读空间：存放从 PCM 读回的数据
//
//#define TEST_WORDS      (TRANSFER_LEN_INIT / 4)       // 1152 * 2 个 32-bit 测试词
//
//#define TEST_PATTERN_BASE 0x55AAAAAA
//
//// ==========================================================================
//// 提取自寄存器表格的 PCM 硬件参数
//// ==========================================================================
//#define PCM_CMD_WRITE   0x00000114  // 写操作 (接收 DMA 数据)
//#define PCM_CMD_READ    0x00000104  // 读操作 (发送数据给 DMA)
//
//#define PCM_TEST_ADDR   0x00000000 // PCM 内部测试起始地址
//
//// ==========================================================================
//// PCM 寄存器映射 (根据 RTL slv_reg5, 6, 7)
//// ==========================================================================
//#define PCM_REG_ADDR    0x14  // slv_reg5: sys_addr[28:0]
//#define PCM_REG_LEN     0x18  // slv_reg6: sys_len[28:0]
//#define PCM_REG_CMD     0x1C  // slv_reg7: [7:0]=sys_cmd, [8]=axi_cmd_vld
//#define PCM_REG_PCM_CTRL 0x08 // slv_reg2: PCM 控制寄存器
//#define PCM_REG_STATE   0x0C  // slv_reg3: PCM 状态寄存器
//
//#define PCM_STATE_CMD_READY_MASK 0x1U  // bit0: cmd_ready
//
//// ==========================================================================
//// AXI DMA (Simple Mode) 寄存器偏移
//// ==========================================================================
//#define S2MM_SR_OFFSET  0x34
//
//
//// ==========================================================================
//// AXI DMA (Simple Mode) 中断
//// ==========================================================================
//#define DMA_DEV_ID XPAR_AXIDMA_0_DEVICE_ID
//#define RX_INTR_ID XPAR_FABRIC_AXIDMA_0_S2MM_INTROUT_VEC_ID
//#define TX_INTR_ID XPAR_FABRIC_AXIDMA_0_MM2S_INTROUT_VEC_ID
//#define INTC_DEVICE_ID XPAR_SCUGIC_SINGLE_DEVICE_ID
//#define RESET_TIMEOUT_COUNTER 10000 //复位时间
//
//
///************************** Function Prototypes ******************************/
//static int setup_intr_system(XScuGic * int_ins_ptr, XAxiDma * axidma_ptr,u16 tx_intr_id, u16 rx_intr_id);
//static void disable_intr_system(XScuGic * int_ins_ptr, u16 tx_intr_id,u16 rx_intr_id);
//static void tx_intr_handler(void *callback);
//static void rx_intr_handler(void *callback);
//
//// ==========================================================================
//// 全局变量
//// ==========================================================================
//XAxiDma AxiDma; // DMA 实例对象
//static XScuGic intc; //中断控制器的实例
//volatile int tx_done; //发送完成标志
//volatile int rx_done; //接收完成标志
//volatile int error; //传输出错标志
//
//
///************************** Function Definitions *****************************/
//void delay(int cnt){
//    int k;
//    volatile uint64_t temp;
//    for(k=0; k<cnt; k++){
//        temp = Xil_In32(PCM_BASEADDR);
//    }
//}
//
//// 毫秒级延时函数
//void delay_ms(u32 ms) {
//    usleep(ms * 1000);
//}
//
//// 微秒级延时函数
//void delay_us(u32 us) {
//    usleep(us);
//}
//
//// PCM 软复位和 FIFO flush
//static void pcm_soft_reset_and_flush(void) {
//    xil_printf("INFO: PCM soft-reset and FIFO flush...\r\n");
//
//    // 软复位 (bit1)
//    Xil_Out32(PCM_BASEADDR + PCM_REG_PCM_CTRL, 0x00000002U);
//    delay(1024U);
//    Xil_Out32(PCM_BASEADDR + PCM_REG_PCM_CTRL, 0x00000000U);
//    delay(1024U);
//
//    // FIFO flush (bit2/3)
//    Xil_Out32(PCM_BASEADDR + PCM_REG_PCM_CTRL, 0x0000000CU);
//    delay(1024U);
//    Xil_Out32(PCM_BASEADDR + PCM_REG_PCM_CTRL, 0x00000000U);
//
//    xil_printf("INFO: PCM soft-reset and FIFO flush done\r\n");
//}
//
//// 轮询等待 PCM 命令完成
//static int wait_pcm_cmd_done(const char *phase_name, u32 timeout_count) {
//    u32 timeout = timeout_count;
//    u32 state = 0;
//
//    while (timeout--) {
//        state = Xil_In32(PCM_BASEADDR + PCM_REG_STATE);
//        // 当 cmd_ready 为 1 时，表示命令已完成
//        if ((state & PCM_STATE_CMD_READY_MASK) != 0U) {
//            xil_printf("INFO: %s PCM command done (STATE=0x%08X)\r\n", phase_name, state);
//            return XST_SUCCESS;
//        }
//    }
//
//    state = Xil_In32(PCM_BASEADDR + PCM_REG_STATE);
//    xil_printf("WARN: %s PCM command timeout (STATE=0x%08X)\r\n", phase_name, state);
//    return XST_FAILURE;
//}
//
//
//
//int main() {
//    int error_count = 0;
//    u32 tx_status, rx_status;
//    int Status;
//    int i = 0;
//    XAxiDma_Config *Config;
//
//    xil_printf("\r\n========================================\r\n");
//    xil_printf("  Full System Test with XAxiDma Driver\r\n");
//    xil_printf("  (Polling Mode - No Interrupts)\r\n");
//    xil_printf("========================================\r\n");
//
//    // ==========================================
//    // 步骤 0: 初始化 DMA 对象
//    // ==========================================
//    Config = XAxiDma_LookupConfig(DMA_DEV_ID);
//    if (!Config) {
//        xil_printf("No config found for DMA\r\n");
//        return XST_FAILURE;
//    }
//
//    //初始化DMA引擎
//    Status = XAxiDma_CfgInitialize(&AxiDma, Config);
//    if (Status != XST_SUCCESS) {
//        xil_printf("DMA Initialization failed %d\r\n", Status);
//        return XST_FAILURE;
//    }
//
//    //建立中断系统
//    Status = setup_intr_system(&intc, &AxiDma, TX_INTR_ID, RX_INTR_ID);
//    if (Status != XST_SUCCESS) {
//        xil_printf("Failed intr setup\r\n");
//        return XST_FAILURE;
//    }
//
//    //初始化标志信号
//    tx_done = 0;
//    rx_done = 0;
//    error = 0;
//
//    // ==========================================
//    // 步骤 0.5: PCM 初始化 (软复位、FIFO flush)
//    // ==========================================
//
//    pcm_soft_reset_and_flush();
//
//    // ==========================================
//    // 步骤 1: 格式化 BRAM (总共 18KB: 前 9KB TX + 后 9KB RX)
//    // ==========================================
//    xil_printf("INFO: Formatting TX & RX BRAM buffers...\r\n");
//    xil_printf("INFO: TX_BUFFER_BASE = 0x%08X (4.5KB)\r\n", TX_BUFFER_BASE);
//    xil_printf("INFO: RX_BUFFER_BASE = 0x%08X (4.5KB)\r\n", RX_BUFFER_BASE);
//
//    for (int i = 0; i < TEST_WORDS; i++) {
//        Xil_Out32(TX_BUFFER_BASE + (i * 4), TEST_PATTERN_BASE + i);
//        Xil_Out32(RX_BUFFER_BASE + (i * 4), 0x00000000);
//    }
//
//    // ==========================================
//    // 步骤 2: 阶段一 -> BRAM 写入 PCM
//    // ==========================================
//    xil_printf("INFO: Phase 1 - Writing Data to PCM...\r\n");
//
//    //delay_ms(30000);
//
//    // 2.1 使用稳定的 API 启动上游 DMA 发送 (MM2S)
//
//    Xil_DCacheFlushRange((INTPTR)TX_BUFFER_BASE, TRANSFER_LEN_INIT);
//
//    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)TX_BUFFER_BASE, TRANSFER_LEN_INIT, XAXIDMA_DMA_TO_DEVICE);
//    if (Status != XST_SUCCESS) {
//        xil_printf("XAxiDma_SimpleTransfer(MM2S) failed! %d\r\n", Status);
//        return XST_FAILURE;
//    }
//
//    //2.5 DMA传输完成
//    while (!tx_done);
//    tx_done = 0;
//    xil_printf("INFO: DMA Tx complete!\r\n");
//
//    // 2.3 配置 PCM 准备接收数据 (Write Command) 发送第一份4.5kb数据
//    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR);
//    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN,  144);  // 144 个 32-bit 字 = 576 字节
//    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD,  PCM_CMD_WRITE);
//
//    // 2.3 配置 PCM 准备接收数据 (Write Command) 发送第二份4.5kb数据
//    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144);
//    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN,  144);  // 144 个 32-bit 字 = 576 字节
//    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD,  PCM_CMD_WRITE);
//    // 2.3 配置 PCM 准备接收数据 (Write Command) 发送第二份4.5kb数据
//    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144);
//    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN,  144);  // 144 个 32-bit 字 = 576 字节
//    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD,  PCM_CMD_WRITE);
//
//    delay_us(20);
//
//    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)TX_BUFFER_BASE + TRANSFER_LEN, TRANSFER_LEN, XAXIDMA_DMA_TO_DEVICE);
//    if (Status != XST_SUCCESS) {
//        xil_printf("XAxiDma_SimpleTransfer(MM2S) failed! %d\r\n", Status);
//        return XST_FAILURE;
//    }
//    while (!tx_done);
//
//    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)TX_BUFFER_BASE + TRANSFER_LEN, TRANSFER_LEN, XAXIDMA_DMA_TO_DEVICE);
//    if (Status != XST_SUCCESS) {
//        xil_printf("XAxiDma_SimpleTransfer(MM2S) failed! %d\r\n", Status);
//        return XST_FAILURE;
//    }
//
//
////      //2.4连续发3次
////      int n = 0;
////       for(n =0 ; n < 3; n ++){
////           tx_done = 0;
////           Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)TX_BUFFER_BASE, TRANSFER_LEN, XAXIDMA_DMA_TO_DEVICE);
////           if (Status != XST_SUCCESS) {
////               xil_printf("XAxiDma_SimpleTransfer(MM2S) failed! %d\r\n", Status);
////               return XST_FAILURE;
////           }
//
////           //2.5 DMA传输完成
////           while (!tx_done);
////           xil_printf("INFO: DMA Tx complete %d!\r\n",n);
//
////           // 2.3 配置 PCM 准备接收数据 (Write Command) 发送第一份4.5kb数据
////           Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144 * (n+ 2));
////           Xil_Out32(PCM_BASEADDR + PCM_REG_LEN,  144);  // 144 个 32-bit 字 = 576 字节
////           Xil_Out32(PCM_BASEADDR + PCM_REG_CMD,  PCM_CMD_WRITE);
//
////           delay_us(21);
////    }
//
//
//    // 2.4 轮询等待 PCM 命令完成
//    // if (wait_pcm_cmd_done("WRITE", 10000000) != XST_SUCCESS) {
//    //     xil_printf("WARN: PCM write command timeout, continue anyway\r\n");
//    // }
//    // xil_printf("INFO: PCM Write Complete.\r\n");
//
//
//
//    // ==========================================
//    // 步骤 3: 阶段二 -> PCM 读出到 BRAM
//    // ==========================================
//
//    xil_printf("INFO: Phase 2 - Reading Data from PCM...\r\n");
//
//    // // 3.1 优先使用 API 启动接收端 DMA 接收 (S2MM)
//    // for(n =0 ; n < 5; n ++){
//    // 	rx_done = 0;
//    //     error = 0;
//
//    //     Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)RX_BUFFER_BASE + n*TRANSFER_LEN, TRANSFER_LEN, XAXIDMA_DEVICE_TO_DMA);
//    //     if (Status != XST_SUCCESS) {
//    //         xil_printf("XAxiDma_SimpleTransfer(S2MM) failed1! %d\r\n", Status);
//    //         return XST_FAILURE;
//    //     }
//
//    //     Xil_DCacheFlushRange((INTPTR)RX_BUFFER_BASE, TRANSFER_LEN_INIT);
//
//    //     // 3.2 下达指令给发送端 PCM 吐出数据 (Read Command)
//    //     Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144 * n);
//    //     Xil_Out32(PCM_BASEADDR + PCM_REG_LEN,  144);  // 144 个 32-bit 字 = 576 字节
//    //     Xil_Out32(PCM_BASEADDR + PCM_REG_CMD,  PCM_CMD_READ);
//
//    //     while (!rx_done);
//    //     xil_printf("INFO: DMA Rx complete %d!\r\n",n);
//    // }
//
//    //第1次读pcm
//    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)RX_BUFFER_BASE , TRANSFER_LEN, XAXIDMA_DEVICE_TO_DMA);
//    if (Status != XST_SUCCESS) {
//        xil_printf("XAxiDma_SimpleTransfer(S2MM) failed1! %d\r\n", Status);
//        return XST_FAILURE;
//    }
//    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR );
//    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN,  144);  // 144 个 32-bit 字 = 576 字节
//    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD,  PCM_CMD_READ);
//    while (!rx_done);
//    rx_done = 0;
//    xil_printf("INFO: DMA Rx complete1!\r\n");
//
//
//    //第2次读pcm
////    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)RX_BUFFER_BASE + TRANSFER_LEN, TRANSFER_LEN, XAXIDMA_DEVICE_TO_DMA);
////    if (Status != XST_SUCCESS) {
////        xil_printf("XAxiDma_SimpleTransfer(S2MM) failed2! %d\r\n", Status);
////        return XST_FAILURE;
////    }
//    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144);
//    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN,  144);  // 144 个 32-bit 字 = 576 字节
//    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD,  PCM_CMD_READ);
//    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)RX_BUFFER_BASE + TRANSFER_LEN, TRANSFER_LEN, XAXIDMA_DEVICE_TO_DMA);
//    if (Status != XST_SUCCESS) {
//        xil_printf("XAxiDma_SimpleTransfer(S2MM) failed2! %d\r\n", Status);
//        return XST_FAILURE;
//    }
//
//    int timeout = 10000000;
//    while (!rx_done && timeout > 0) { timeout--; }
//    if (timeout == 0) {
//        xil_printf("Timeout! DMA S2MM Status: 0x%08X\r\n", XAxiDma_ReadReg(AxiDma.RegBase + XAXIDMA_RX_OFFSET, XAXIDMA_SR_OFFSET));
//    }
//    rx_done = 0;
//    xil_printf("INFO: DMA Rx complete2!\r\n");
//
//    //第3次读pcm
//    Status = XAxiDma_SimpleTransfer(&AxiDma, (UINTPTR)RX_BUFFER_BASE + TRANSFER_LEN * 2, TRANSFER_LEN, XAXIDMA_DEVICE_TO_DMA);
//    if (Status != XST_SUCCESS) {
//        xil_printf("XAxiDma_SimpleTransfer(S2MM) failed3! %d\r\n", Status);
//        return XST_FAILURE;
//    }
//    Xil_Out32(PCM_BASEADDR + PCM_REG_ADDR, PCM_TEST_ADDR + 144 );
//    Xil_Out32(PCM_BASEADDR + PCM_REG_LEN,  144);  // 144 个 32-bit 字 = 576 字节
//    Xil_Out32(PCM_BASEADDR + PCM_REG_CMD,  PCM_CMD_READ);
//    while (!rx_done);
//    rx_done = 0;
//    xil_printf("INFO: DMA Rx complete3!\r\n");
//
//    // 3.3 等待读出完成
//    i = 0;
//    while (XAxiDma_Busy(&AxiDma, XAXIDMA_DEVICE_TO_DMA)) {
//        i++;
//        if (i == 2000000) {
//             xil_printf("ERROR: DMA S2MM Timeout! DMASR=0x%08X\r\n", XAxiDma_ReadReg(AxiDma.RegBase + XAXIDMA_RX_OFFSET, XAXIDMA_SR_OFFSET));
//             return XST_FAILURE;
//        }
//    }
//    xil_printf("INFO: DMA Rx complete!\r\n");
//
//    // 3.4 轮询等待 PCM 命令完成
//    if (wait_pcm_cmd_done("READ", 10000000) != XST_SUCCESS) {
//        xil_printf("WARN: PCM read command timeout, continue anyway\r\n");
//    }
//    xil_printf("INFO: PCM Read Complete.\r\n");
//
//    delay(5000);
//
//    // ==========================================
//    // 步骤 4: 校验数据并打印前 100 个数据
//    // ==========================================
//    xil_printf("\r\nINFO: Verifying RX BRAM Data...\r\n");
//    Xil_DCacheInvalidateRange((INTPTR)RX_BUFFER_BASE, TRANSFER_LEN);
//
//    // 打印 TX BRAM 写入的数据 (前 100 个字)
//    xil_printf("\r\n========== TX BRAM Written Data (First 100 words) ==========\r\n");
//    for (int i = 0; i < 100; i++) {
//        u32 tx_data = Xil_In32(TX_BUFFER_BASE + (i * 4));
//        xil_printf("TX[0x%04X] = 0x%08X\r\n", (i * 4), tx_data);
//    }
//
//    // 打印 RX BRAM 接收的数据 (前 100 个字)
//    xil_printf("\r\n========== RX BRAM Received Data (First 100 words) ==========\r\n");
//    for (int i = 0; i < 500; i++) {
//        u32 expected = TEST_PATTERN_BASE + i;
//        u32 read_data = Xil_In32(RX_BUFFER_BASE + (i * 4));
//
//        if (read_data != expected) {
//            error_count++;
//            xil_printf("RX[0x%04X] = 0x%08X (Expected: 0x%08X) [MISMATCH]\r\n",
//                       (i * 4), read_data, expected);
//        } else {
//            xil_printf("RX[0x%04X] = 0x%08X [OK]\r\n", (i * 4), read_data);
//        }
//    }
//
//    // 统计全部数据的错误
//    xil_printf("\r\n========== Full Data Verification (All 1152 words) ==========\r\n");
//    error_count = 0;
//    for (int i = 0; i < TEST_WORDS; i++) {
//        u32 expected = TEST_PATTERN_BASE + i;
//        u32 read_data = Xil_In32(RX_BUFFER_BASE + (i * 4));
//
//        if (read_data != expected) {
//            error_count++;
//        }
//    }
//
//    // ==========================================
//    // 步骤 5: 打印结果
//    // ==========================================
//    xil_printf("\r\n----------------------------------------\r\n");
//    if (error_count == 0) {
//        xil_printf("RESULT: [ PASS ] Full Path Test Successful!\r\n");
//        for(int i = 0; i < 4; i++){
//            xil_printf("  Addr 0x%08X -> Data: 0x%08X\r\n",
//                       RX_BUFFER_BASE + (i * 4), Xil_In32(RX_BUFFER_BASE + (i * 4)));
//        }
//    } else {
//        xil_printf("RESULT: [ FAIL ] Data mismatch! %d errors out of %d words.\r\n", error_count, TEST_WORDS);
//    }
//    xil_printf("========================================\r\n");
//
//    return 0;
//}
//
///************************** DMA IRQ *****************************/
////DMA TX中断处理函数
//static void tx_intr_handler(void *callback)
//{
//    int timeout;
//    u32 irq_status;
//    XAxiDma *axidma_inst = (XAxiDma *) callback;
//
//    //读取待处理的中断
//    irq_status = XAxiDma_IntrGetIrq(axidma_inst, XAXIDMA_DMA_TO_DEVICE);
//    //确认待处理的中断
//    XAxiDma_IntrAckIrq(axidma_inst, irq_status, XAXIDMA_DMA_TO_DEVICE);
//
//    //Tx出错
//    if ((irq_status & XAXIDMA_IRQ_ERROR_MASK)) {
//        error = 1;
//        xil_printf("!!! S2MM DMA Error IRQ Status: 0x%08X !!!\r\n", irq_status);
//        XAxiDma_Reset(axidma_inst);
//        timeout = RESET_TIMEOUT_COUNTER;
//        while (timeout) {
//            if (XAxiDma_ResetIsDone(axidma_inst))
//            break;
//            timeout -= 1;
//        }
//        return;
//    }
//
//    //Tx完成
//    if ((irq_status & XAXIDMA_IRQ_IOC_MASK))
//    tx_done = 1;
//}
//
////DMA RX中断处理函数
//static void rx_intr_handler(void *callback)
//{
//    u32 irq_status;
//    int timeout;
//    XAxiDma *axidma_inst = (XAxiDma *) callback;
//
//    irq_status = XAxiDma_IntrGetIrq(axidma_inst, XAXIDMA_DEVICE_TO_DMA);
//    XAxiDma_IntrAckIrq(axidma_inst, irq_status, XAXIDMA_DEVICE_TO_DMA);
//
//    //Rx出错
//    if ((irq_status & XAXIDMA_IRQ_ERROR_MASK)) {
//        error = 1;
//        xil_printf("!!! S2MM DMA ERROR IRQ: 0x%08X !!!\r\n", irq_status);
//        XAxiDma_Reset(axidma_inst);
//        timeout = RESET_TIMEOUT_COUNTER;
//        while (timeout) {
//            if (XAxiDma_ResetIsDone(axidma_inst))
//            break;
//            timeout -= 1;
//        }
//        return;
//    }
//    //Rx完成
//    if ((irq_status & XAXIDMA_IRQ_IOC_MASK))
//        rx_done = 1;
//}
//
////建立DMA中断系统
//// @param int_ins_ptr是指向XScuGic实例的指针
//// @param AxiDmaPtr是指向DMA引擎实例的指针
//// @param tx_intr_id是TX通道中断ID
//// @param rx_intr_id是RX通道中断ID
//// @return：成功返回XST_SUCCESS，否则返回XST_FAILURE
//static int setup_intr_system(XScuGic * int_ins_ptr, XAxiDma * axidma_ptr,u16 tx_intr_id, u16 rx_intr_id)
//{
//    int status;
//    XScuGic_Config *intc_config;
//
//    //初始化中断控制器驱动
//    intc_config = XScuGic_LookupConfig(INTC_DEVICE_ID);
//    if (NULL == intc_config) {
//    return XST_FAILURE;
//    }
//    status = XScuGic_CfgInitialize(int_ins_ptr, intc_config,
//    intc_config->CpuBaseAddress);
//    if (status != XST_SUCCESS) {
//    return XST_FAILURE;
//    }
//
//    //设置优先级和触发类型
//    XScuGic_SetPriorityTriggerType(int_ins_ptr, tx_intr_id, 0xA0, 0x3);
//    XScuGic_SetPriorityTriggerType(int_ins_ptr, rx_intr_id, 0xA0, 0x3);
//
//    //为中断设置中断处理函数
//    status = XScuGic_Connect(int_ins_ptr, tx_intr_id,
//    (Xil_InterruptHandler) tx_intr_handler, axidma_ptr);
//    if (status != XST_SUCCESS) {
//    return status;
//    }
//
//    status = XScuGic_Connect(int_ins_ptr, rx_intr_id,
//    (Xil_InterruptHandler) rx_intr_handler, axidma_ptr);
//    if (status != XST_SUCCESS) {
//    return status;
//    }
//
//    XScuGic_Enable(int_ins_ptr, tx_intr_id);
//    XScuGic_Enable(int_ins_ptr, rx_intr_id);
//
//    //启用来自硬件的中断
//    Xil_ExceptionInit();
//    Xil_ExceptionRegisterHandler(XIL_EXCEPTION_ID_INT,
//    (Xil_ExceptionHandler) XScuGic_InterruptHandler,
//    (void *) int_ins_ptr);
//    Xil_ExceptionEnable();
//
//    //使能DMA中断
//    XAxiDma_IntrEnable(&AxiDma, XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DMA_TO_DEVICE);
//    XAxiDma_IntrEnable(&AxiDma, XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DEVICE_TO_DMA);
//
//    return XST_SUCCESS;
//}
//
////此函数禁用DMA引擎的中断
//static void disable_intr_system(XScuGic * int_ins_ptr, u16 tx_intr_id,u16 rx_intr_id)
//{
//    XScuGic_Disconnect(int_ins_ptr, tx_intr_id);
//    XScuGic_Disconnect(int_ins_ptr, rx_intr_id);
//}
//
//
