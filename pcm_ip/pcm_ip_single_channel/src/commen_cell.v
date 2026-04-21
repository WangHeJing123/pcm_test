// company name: SCMI
// author: wu minglei
// date: 2025-04-14
// version: 1.0
// description: simple commen cell
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-04-14  | first version
// 1.1      | 2025-05-15  | add dff_latch
// 1.2      | 2025-06-26  | fix sync_fifo bug: full signal error
// 1.3      | 2025-08-14  | add async_fifo; fix sync_fifo、sync_xx bug
// --------------------------------------------------------------------------

//----------------------- pilpeline or sync module --------------------------
module dff_pipe#(
    parameter DWIDTH = 32
)(
    input clk,
    input rst_n,
    input en,
    input [DWIDTH-1:0] din,
    output reg [DWIDTH-1:0] dout
);
    always @(posedge clk or negedge rst_n) begin
        if(~rst_n)
            dout <= 'h0;
        else if(en)
            dout <= din;
    end

endmodule

module dff_latch#(
    parameter DWIDTH = 32
)(
    input clk,
    input rst_n,
    input set,
    input clr,
    input [DWIDTH-1:0] din,
    output reg [DWIDTH-1:0] dout
);
    always @(posedge clk or negedge rst_n) begin
        if(~rst_n)
            dout <= 'h0;
        else if(clr)
            dout <= 'h0;
        else if(set)
            dout <= din;
    end
endmodule

module edge_detect(
    input clk, 
    input rst_n, 
    input din,
    output pos_edge,
    output neg_edge 
); 
    wire din_dly;
    dff_pipe #( .DWIDTH(1)) u_din_dly ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(din), .dout(din_dly) );
    
    assign pos_edge = din && ~din_dly;
    assign neg_edge = ~din && din_dly;

endmodule

// async pulse sync
    // note for use:
    // ---- 1: "din" is pulse in tx_clk domoan, pulse mean only 1T high level
    // ---- 2: continue "din" input must have internal time, time need more than rx_clk period
    // ---- 3: "rst_n" input should in tx_clk domain
module sync_pu(
    input   tx_clk,
    input   rx_clk,
    input   rst_n ,
    input   din   ,
    output  dout 
);

    reg pulse_in; // tx_clk domain
    reg pulse_in_dly0,pulse_in_dly1,pulse_in_dly2; // rx clk domain

    always @(posedge tx_clk or negedge rst_n) begin
        if(~rst_n) begin
            pulse_in <= 1'b0;
        end else begin
            pulse_in <= din ^ pulse_in;
        end
    end

    always @(posedge rx_clk or negedge rst_n) begin
        if(~rst_n) begin
            pulse_in_dly0 <= 1'b0;
            pulse_in_dly1 <= 1'b0;
            pulse_in_dly2 <= 1'b0;
        end else begin
            pulse_in_dly0 <= pulse_in;
            pulse_in_dly1 <= pulse_in_dly0;
            pulse_in_dly2 <= pulse_in_dly1;
        end
    end

    assign dout = pulse_in_dly1 ^ pulse_in_dly2;

endmodule

// async pulse sync
module sync_le(
    input   tx_clk,
    input   rx_clk,
    input   rst_n ,
    input   din   ,
    output  dout 
);

    reg din_dly0;
    reg din_dly1,din_dly2;

    always @(posedge tx_clk or negedge rst_n) begin
        if(~rst_n) begin
            din_dly0 <= 1'b0;
        end else begin
            din_dly0 <= din;
        end
    end

    always @(posedge rx_clk or negedge rst_n) begin
        if(~rst_n) begin
            din_dly1 <= 1'b0;
            din_dly2 <= 1'b0;
        end else begin
            din_dly1 <= din_dly0;
            din_dly2 <= din_dly1;
        end
    end

    assign dout = din_dly2;


endmodule

//------------------------------ fifo ----------------------------------------
module sync_fifo #(
    parameter DATA_WIDTH = 32,
    parameter DEPTH = 1024
)(
    input                       clk,
    input                       rst_n,
    input                       wr_en,
    input                       rd_en,
    input [DATA_WIDTH-1:0]      wdata,
    output reg [DATA_WIDTH-1:0] rdata,
    output                      full,
    output                      empty  
);
    parameter ADDR_WIDTH = $clog2(DEPTH);
    parameter PTR_WIDTH = ADDR_WIDTH+1;

    // Hint synthesis to use block RAM for large FIFOs
    reg [DATA_WIDTH-1:0]        mem [0:DEPTH-1];
    reg [PTR_WIDTH-1:0]         rd_ptr, wr_ptr;

    // write
    always @(posedge clk or negedge rst_n) begin
        if(~rst_n) begin
            wr_ptr <= 'h0;
        end else if(wr_en && ~full) begin
            mem[wr_ptr[ADDR_WIDTH-1:0]] <= wdata;
            wr_ptr <= wr_ptr + 1'b1;
        end
    end

    // read
    always @(posedge clk or negedge rst_n) begin
        if(~rst_n) begin
            rd_ptr <= 'h0;
            rdata <= 'h0;
        end else if(rd_en && ~empty) begin
            rdata <= mem[rd_ptr[ADDR_WIDTH-1:0]];
            rd_ptr <= rd_ptr + 1'b1;
        end
    end
    
    assign full = (wr_ptr[ADDR_WIDTH-1:0] == rd_ptr[ADDR_WIDTH-1:0]) && (wr_ptr[ADDR_WIDTH] != rd_ptr[ADDR_WIDTH]);
    assign empty = (wr_ptr == rd_ptr);

endmodule

module async_fifo#(
    parameter DATA_WIDTH    = 32,
    parameter DEPTH         = 1024,
    parameter ADDR_WIDTH    = $clog2(DEPTH)
)(
    // 写端口
    input                   wr_clk,      // 写时钟
    input                   wr_rstn,    // 写复位（低有效）
    input                   wr_en,       // 写使能
    input  [DATA_WIDTH-1:0] wdata,       // 写数据
    
    // 读端口（读时钟域）
    input                   rd_clk,      // 读时钟
    input                   rd_rstn,    // 读复位（低有效）
    input                   rd_en,       // 读使能
    output reg [DATA_WIDTH-1:0] rdata,       // 读数据
    
    // 状态标志
    output                  full,        // FIFO满标志（写时钟域）
    output                  empty,       // FIFO空标志（读时钟域）
    output [ADDR_WIDTH:0]   count        // 当前数据量（可选）
);

    (* ram_style = "block" *) reg [DATA_WIDTH-1:0] mem [DEPTH-1:0];

    // Write clock doamin
    reg [ADDR_WIDTH:0] wr_ptr;  // 写指针（比地址多1位用于检测满状态）

    always @(posedge wr_clk or negedge wr_rstn) begin
        if (!wr_rstn) begin
            wr_ptr <= 'h0;
        end else if (wr_en && !full) begin
            mem[wr_ptr[ADDR_WIDTH-1:0]] <= wdata;
            wr_ptr <= wr_ptr + 1'b1;
        end
    end

    // Read clock doamin
    reg [ADDR_WIDTH:0] rd_ptr;  // 读指针（比地址多1位用于检测空状态）

    always @(posedge rd_clk or negedge rd_rstn) begin
        if (!rd_rstn) begin
            rd_ptr <= 'h0;
        end else if (rd_en && !empty) begin
            rd_ptr <= rd_ptr + 1'b1;
        end
    end

     always @(posedge rd_clk or negedge rd_rstn) begin
        if (!rd_rstn) begin
            rdata <= 'h0;
        end else begin
            if (rd_en && !empty) begin
                rdata <= mem[rd_ptr[ADDR_WIDTH-1:0]];
            end
        end
    end

    // bin to gray function
    function [ADDR_WIDTH:0] bin2gray;
        input [ADDR_WIDTH:0] bin;
        begin
            bin2gray = bin ^ (bin >> 1);
        end
    endfunction

    wire [ADDR_WIDTH:0] wr_ptr_gray;
    wire [ADDR_WIDTH:0] rd_ptr_gray;
    reg  [ADDR_WIDTH:0] wr_ptr_gray_sync1, wr_ptr_gray_sync2;
    reg  [ADDR_WIDTH:0] rd_ptr_gray_sync1, rd_ptr_gray_sync2;

    // 写指针格雷码转换
    assign wr_ptr_gray = bin2gray(wr_ptr);

    // 读指针格雷码转换
    assign rd_ptr_gray = bin2gray(rd_ptr);

    // 同步读指针到写时钟域（用于检测full）
    always @(posedge wr_clk or negedge wr_rstn) begin
        if (!wr_rstn) begin
            {rd_ptr_gray_sync2, rd_ptr_gray_sync1} <= 0;
        end else begin
            {rd_ptr_gray_sync2, rd_ptr_gray_sync1} <= {rd_ptr_gray_sync1, rd_ptr_gray};
        end
    end

    // 同步写指针到读时钟域（用于检测empty）
    always @(posedge rd_clk or negedge rd_rstn) begin
        if (!rd_rstn) begin
            {wr_ptr_gray_sync2, wr_ptr_gray_sync1} <= 0;
        end else begin
            {wr_ptr_gray_sync2, wr_ptr_gray_sync1} <= {wr_ptr_gray_sync1, wr_ptr_gray};
        end
    end

    assign empty = (rd_ptr_gray == wr_ptr_gray_sync2);

    assign full = (wr_ptr_gray == {~rd_ptr_gray_sync2[ADDR_WIDTH:ADDR_WIDTH-1], 
                                   rd_ptr_gray_sync2[ADDR_WIDTH-2:0]});

    assign count = wr_ptr - rd_ptr;


endmodule
//--------------------------- fpga model -------------------------------------
module fpga_ram_model#(
    parameter DWIDTH = 32,
    parameter DEPTH = 32,
    parameter AWIDTH = 6
)(
    input clk,
    input cs,
    input we,
    input [AWIDTH-1:0] addr,
    input [DWIDTH-1:0] din,
    output reg [DWIDTH-1:0] dout
);

    reg [DWIDTH-1:0] ram [DEPTH-1:0];

    always @(posedge clk ) begin
        if(cs & we)
            ram[addr] <= din;
    end

    assign dout_tmp = ram[addr];

    always @(posedge clk ) begin
        if(cs)
            dout <= dout_tmp;
    end

endmodule

//--------------------------- fpga primitive -------------------------------
module mmcm2_adv_inst#(
  parameter CLKIN1_PERIOD       = 10.000,
  parameter CLKFBOUT_MULT_F     = 12.000,
  parameter DIVCLK_DIVIDE       = 1,
  parameter CLKOUT0_DIVIDE_F    = 25.000,
  parameter CLKOUT1_DIVIDE      = 15,
  parameter CLKOUT2_DIVIDE      = 5,
  parameter CLKOUT3_DIVIDE      = 10,
  parameter CLKOUT4_DIVIDE      = 1,
  parameter CLKOUT5_DIVIDE      = 1,
  parameter CLKOUT6_DIVIDE      = 1
)(
    input  ref_clk  ,
    input  rst_n    ,                   // low active
    output CLKOUT0  ,
    output CLKOUT0B ,
    output CLKOUT1  ,
    output CLKOUT1B ,
    output CLKOUT2  ,
    output CLKOUT2B ,
    output CLKOUT3  ,
    output CLKOUT3B ,
    output CLKOUT4  ,
    output CLKOUT5  ,
    output locked
);

    wire CLKFBOUT;

    MMCME2_ADV #(
       .BANDWIDTH       ("OPTIMIZED"        ),        // Jitter programming (OPTIMIZED, HIGH, LOW)
       .CLKFBOUT_MULT_F (CLKFBOUT_MULT_F    ),         // Multiply value for all CLKOUT (2.000-64.000).
       .CLKFBOUT_PHASE  (0.0                ),           // Phase offset in degrees of CLKFB (-360.000-360.000).
       // CLKIN_PERIOD: Input clock period in ns to ps resolution (i.e. 33.333 is 30 MHz).
       .CLKIN1_PERIOD   (CLKIN1_PERIOD      ),
       .CLKIN2_PERIOD   (0.0                ),
       // CLKOUT0_DIVIDE - CLKOUT6_DIVIDE: Divide amount for CLKOUT (1-128)
       .CLKOUT1_DIVIDE  (CLKOUT1_DIVIDE     ),
       .CLKOUT2_DIVIDE  (CLKOUT2_DIVIDE     ),
       .CLKOUT3_DIVIDE  (CLKOUT3_DIVIDE     ),
       .CLKOUT4_DIVIDE  (CLKOUT4_DIVIDE     ),
       .CLKOUT5_DIVIDE  (CLKOUT5_DIVIDE     ),
       .CLKOUT6_DIVIDE  (CLKOUT6_DIVIDE     ),
       .CLKOUT0_DIVIDE_F(CLKOUT0_DIVIDE_F   ),         // Divide amount for CLKOUT0 (1.000-128.000).
       // CLKOUT0_DUTY_CYCLE - CLKOUT6_DUTY_CYCLE: Duty cycle for CLKOUT outputs (0.01-0.99).
       .CLKOUT0_DUTY_CYCLE(0.5),
       .CLKOUT1_DUTY_CYCLE(0.5),
       .CLKOUT2_DUTY_CYCLE(0.5),
       .CLKOUT3_DUTY_CYCLE(0.5),
       .CLKOUT4_DUTY_CYCLE(0.5),
       .CLKOUT5_DUTY_CYCLE(0.5),
       .CLKOUT6_DUTY_CYCLE(0.5),
       // CLKOUT0_PHASE - CLKOUT6_PHASE: Phase offset for CLKOUT outputs (-360.000-360.000).
       .CLKOUT0_PHASE(0.0),
       .CLKOUT1_PHASE(0.0),
       .CLKOUT2_PHASE(0.0),
       .CLKOUT3_PHASE(0.0),
       .CLKOUT4_PHASE(0.0),
       .CLKOUT5_PHASE(0.0),
       .CLKOUT6_PHASE(0.0),
       .CLKOUT4_CASCADE("FALSE"),      // Cascade CLKOUT4 counter with CLKOUT6 (FALSE, TRUE)
       .COMPENSATION("ZHOLD"),         // ZHOLD, BUF_IN, EXTERNAL, INTERNAL
       .DIVCLK_DIVIDE(DIVCLK_DIVIDE),              // Master division value (1-106)
       // REF_JITTER: Reference input jitter in UI (0.000-0.999).
       .REF_JITTER1(0.0),
       .REF_JITTER2(0.0),
       .STARTUP_WAIT("FALSE"),         // Delays DONE until MMCM is locked (FALSE, TRUE)
       // Spread Spectrum: Spread Spectrum Attributes
       .SS_EN("FALSE"),                // Enables spread spectrum (FALSE, TRUE)
       .SS_MODE("CENTER_HIGH"),        // CENTER_HIGH, CENTER_LOW, DOWN_HIGH, DOWN_LOW
       .SS_MOD_PERIOD(10000),          // Spread spectrum modulation period (ns) (VALUES)
       // USE_FINE_PS: Fine phase shift enable (TRUE/FALSE)
       .CLKFBOUT_USE_FINE_PS("FALSE"),
       .CLKOUT0_USE_FINE_PS("FALSE"),
       .CLKOUT1_USE_FINE_PS("FALSE"),
       .CLKOUT2_USE_FINE_PS("FALSE"),
       .CLKOUT3_USE_FINE_PS("FALSE"),
       .CLKOUT4_USE_FINE_PS("FALSE"),
       .CLKOUT5_USE_FINE_PS("FALSE"),
       .CLKOUT6_USE_FINE_PS("FALSE")
    )
    MMCME2_ADV_inst (
       // Clock Outputs: 1-bit (each) output: User configurable clock outputs
       .CLKOUT0     (CLKOUT0    ),          // 1-bit output: CLKOUT0
       .CLKOUT0B    (CLKOUT0B   ),          // 1-bit output: Inverted CLKOUT0
       .CLKOUT1     (CLKOUT1    ),          // 1-bit output: CLKOUT1
       .CLKOUT1B    (CLKOUT1B   ),          // 1-bit output: Inverted CLKOUT1
       .CLKOUT2     (CLKOUT2    ),          // 1-bit output: CLKOUT2
       .CLKOUT2B    (CLKOUT2B   ),          // 1-bit output: Inverted CLKOUT2
       .CLKOUT3     (CLKOUT3    ),          // 1-bit output: CLKOUT3
       .CLKOUT3B    (CLKOUT3B   ),          // 1-bit output: Inverted CLKOUT3
       .CLKOUT4     (CLKOUT4    ),          // 1-bit output: CLKOUT4
       .CLKOUT5     (CLKOUT5    ),          // 1-bit output: CLKOUT5
       .CLKOUT6     (CLKOUT6    ),          // 1-bit output: CLKOUT6
       // DRP Ports: 16-bit (each) output: Dynamic reconfiguration ports
       .DO          (           ),          // 16-bit output: DRP data
       .DRDY        (           ),          // 1-bit output: DRP ready
       // Dynamic Phase Shift Ports: 1-bit (each) output: Ports used for dynamic phase shifting of the outputs
       .PSDONE      (           ),          // 1-bit output: Phase shift done
       // Feedback Clocks: 1-bit (each) output: Clock feedback ports
       .CLKFBOUT    (CLKFBOUT   ),          // 1-bit output: Feedback clock
       .CLKFBOUTB   (           ),          // 1-bit output: Inverted CLKFBOUT
       // Status Ports: 1-bit (each) output: MMCM status ports
       .CLKFBSTOPPED(           ),          // 1-bit output: Feedback clock stopped
       .CLKINSTOPPED(           ),          // 1-bit output: Input clock stopped
       .LOCKED      (locked     ),          // 1-bit output: LOCK
       // Clock Inputs: 1-bit (each) input: Clock inputs
       .CLKIN1      (ref_clk    ),          // 1-bit input: Primary clock
       .CLKIN2      (           ),          // 1-bit input: Secondary clock
       // Control Ports: 1-bit (each) input: MMCM control ports
       .CLKINSEL    (1'b1       ),          // 1-bit input: Clock select, High=CLKIN1 Low=CLKIN2
       .PWRDWN      (1'b0       ),          // 1-bit input: Power-down
       .RST         (~rst_n     ),          // 1-bit input: Reset
       // DRP Ports: 7-bit (each) input: Dynamic reconfiguration ports
       .DADDR       (7'h0       ),          // 7-bit input: DRP address
       .DCLK        (1'b0       ),          // 1-bit input: DRP clock
       .DEN         (1'b0       ),          // 1-bit input: DRP enable
       .DI          (16'h0      ),          // 16-bit input: DRP data
       .DWE         (1'b0       ),          // 1-bit input: DRP write enable
       // Dynamic Phase Shift Ports: 1-bit (each) input: Ports used for dynamic phase shifting of the outputs
       .PSCLK       (1'b0       ),          // 1-bit input: Phase shift clock
       .PSEN        (1'b0       ),          // 1-bit input: Phase shift enable
       .PSINCDEC    (1'b0       ),          // 1-bit input: Phase shift increment/decrement
       // Feedback Clocks: 1-bit (each) input: Clock feedback ports
       .CLKFBIN     (CLKFBOUT   )           // 1-bit input: Feedback clock
    );

endmodule

module mmcm4_adv_inst#(
  parameter CLKIN1_PERIOD       = 10.000,
  parameter CLKFBOUT_MULT_F     = 12.000,
  parameter DIVCLK_DIVIDE       = 1,
  parameter CLKOUT0_DIVIDE_F    = 25.000,
  parameter CLKOUT1_DIVIDE      = 15,
  parameter CLKOUT2_DIVIDE      = 5,
  parameter CLKOUT3_DIVIDE      = 10,
  parameter CLKOUT4_DIVIDE      = 1,
  parameter CLKOUT5_DIVIDE      = 1,
  parameter CLKOUT6_DIVIDE      = 1
)(
    input  ref_clk  ,
    input  rst_n    ,                   // low active
    output CLKOUT0  ,
    output CLKOUT0B ,
    output CLKOUT1  ,
    output CLKOUT1B ,
    output CLKOUT2  ,
    output CLKOUT2B ,
    output CLKOUT3  ,
    output CLKOUT3B ,
    output CLKOUT4  ,
    output CLKOUT5  ,
    output CLKOUT6  ,
    output locked
);

    wire CLKFBOUT;

    MMCME4_ADV #(
      .BANDWIDTH            ("OPTIMIZED"        ),          // Jitter programming
      .CLKFBOUT_MULT_F      (CLKFBOUT_MULT_F    ),          // Multiply value for all CLKOUT
      .DIVCLK_DIVIDE        (DIVCLK_DIVIDE      ),          // Master division value
      .CLKFBOUT_PHASE       (0.0                ),          // Phase offset in degrees of CLKFB
      .CLKFBOUT_USE_FINE_PS ("FALSE"            ),          // Fine phase shift enable (TRUE/FALSE)
      .CLKIN1_PERIOD        (CLKIN1_PERIOD      ),            // Input clock period in ns to ps resolution (i.e. 33.333 is 30 MHz).
      .CLKIN2_PERIOD        (0.0                ),            // Input clock period in ns to ps resolution (i.e. 33.333 is 30 MHz).
      // CLKOUT0_DIVIDE - CLKOUT6_DIVIDE: Divide amount for CLKOUT (1-128)
      .CLKOUT0_DIVIDE_F     (CLKOUT0_DIVIDE_F   ),         // Divide amount for CLKOUT0
      .CLKOUT1_DIVIDE       (CLKOUT1_DIVIDE     ),             // Divide amount for CLKOUT (1-128)
      .CLKOUT2_DIVIDE       (CLKOUT2_DIVIDE     ),             // Divide amount for CLKOUT (1-128)
      .CLKOUT3_DIVIDE       (CLKOUT3_DIVIDE     ),             // Divide amount for CLKOUT (1-128)
      .CLKOUT4_DIVIDE       (CLKOUT4_DIVIDE     ),             // Divide amount for CLKOUT (1-128)
      .CLKOUT5_DIVIDE       (CLKOUT5_DIVIDE     ),             // Divide amount for CLKOUT (1-128)
      .CLKOUT6_DIVIDE       (CLKOUT6_DIVIDE     ),             // Divide amount for CLKOUT (1-128)
      // Duty cycle for CLKOUT outputs (0.001-0.999).
      .CLKOUT0_DUTY_CYCLE   (0.5                ),
      .CLKOUT1_DUTY_CYCLE   (0.5                ),
      .CLKOUT2_DUTY_CYCLE   (0.5                ),
      .CLKOUT3_DUTY_CYCLE   (0.5                ),
      .CLKOUT4_DUTY_CYCLE   (0.5                ),
      .CLKOUT5_DUTY_CYCLE   (0.5                ),
      .CLKOUT6_DUTY_CYCLE   (0.5                ),
      // Phase shift for CLKOUT outputs (-360.000-360.000).
      .CLKOUT0_PHASE        (0.0                ),            
      .CLKOUT1_PHASE        (0.0                ),
      .CLKOUT2_PHASE        (0.0                ),
      .CLKOUT3_PHASE        (0.0                ),
      .CLKOUT4_PHASE        (0.0                ),
      .CLKOUT5_PHASE        (0.0                ),
      .CLKOUT6_PHASE        (0.0                ),
      // Fine phase shift enable (TRUE/FALSE)
      .CLKOUT0_USE_FINE_PS  ("FALSE"            ),  
      .CLKOUT1_USE_FINE_PS  ("FALSE"            ),
      .CLKOUT2_USE_FINE_PS  ("FALSE"            ),
      .CLKOUT3_USE_FINE_PS  ("FALSE"            ),
      .CLKOUT4_USE_FINE_PS  ("FALSE"            ),
      .CLKOUT5_USE_FINE_PS  ("FALSE"            ),
      .CLKOUT6_USE_FINE_PS  ("FALSE"            ),
      .CLKOUT4_CASCADE      ("FALSE"            ),      // Divide amount for CLKOUT (1-128)
      .COMPENSATION         ("AUTO"             ),      // Clock input compensation
      .IS_CLKFBIN_INVERTED  (1'b0               ),      // Optional inversion for CLKFBIN
      .IS_CLKIN1_INVERTED   (1'b0               ),      // Optional inversion for CLKIN1
      .IS_CLKIN2_INVERTED   (1'b0               ),      // Optional inversion for CLKIN2
      .IS_CLKINSEL_INVERTED (1'b0               ),      // Optional inversion for CLKINSEL
      .IS_PSEN_INVERTED     (1'b0               ),      // Optional inversion for PSEN
      .IS_PSINCDEC_INVERTED (1'b0               ),      // Optional inversion for PSINCDEC
      .IS_PWRDWN_INVERTED   (1'b0               ),      // Optional inversion for PWRDWN
      .IS_RST_INVERTED      (1'b0               ),      // Optional inversion for RST
      .REF_JITTER1          (0.0                ),      // Reference input jitter in UI (0.000-0.999).
      .REF_JITTER2          (0.0                ),      // Reference input jitter in UI (0.000-0.999).
      .SS_EN                ("FALSE"            ),      // Enables spread spectrum
      .SS_MODE              ("CENTER_HIGH"      ),      // Spread spectrum frequency deviation and the spread type
      .SS_MOD_PERIOD        (10000              ),      // Spread spectrum modulation period (ns)
      .STARTUP_WAIT         ("FALSE"            )       // Delays DONE until MMCM is locked
   )
   MMCME4_ADV_inst (
      .CDDCDONE(CDDCDONE),         // 1-bit output: Clock dynamic divide done
      .CLKFBOUT             (CLKFBOUT           ),      // 1-bit output: Feedback clock
      .CLKFBOUTB            (                   ),      // 1-bit output: Inverted CLKFBOUT
      
      .CLKOUT0              (CLKOUT0            ),      // 1-bit output: CLKOUT0
      .CLKOUT0B             (CLKOUT0B           ),      // 1-bit output: Inverted CLKOUT0
      .CLKOUT1              (CLKOUT1            ),      // 1-bit output: CLKOUT1
      .CLKOUT1B             (CLKOUT1B           ),      // 1-bit output: Inverted CLKOUT1
      .CLKOUT2              (CLKOUT2            ),      // 1-bit output: CLKOUT2
      .CLKOUT2B             (CLKOUT2B           ),      // 1-bit output: Inverted CLKOUT2
      .CLKOUT3              (CLKOUT3            ),      // 1-bit output: CLKOUT3
      .CLKOUT3B             (CLKOUT3B           ),      // 1-bit output: Inverted CLKOUT3
      .CLKOUT4              (CLKOUT4            ),      // 1-bit output: CLKOUT4
      .CLKOUT5              (CLKOUT5            ),      // 1-bit output: CLKOUT5
      .CLKOUT6              (CLKOUT6            ),      // 1-bit output: CLKOUT6
      .LOCKED               (locked             ),      // 1-bit output: LOCK

      .DO                   (                   ),      // 16-bit output: DRP data output
      .DRDY                 (                   ),      // 1-bit output: DRP ready
      .CLKFBSTOPPED         (                   ),      // 1-bit output: Feedback clock stopped
      .CLKINSTOPPED         (                   ),      // 1-bit output: Input clock stopped
      .PSDONE               (                   ),      // 1-bit output: Phase shift done

      .CDDCREQ              (1'b0               ),      // 1-bit input: Request to dynamic divide clock
      .CLKFBIN              (CLKFBOUT           ),      // 1-bit input: Feedback clock
      .CLKIN1               (ref_clk            ),      // 1-bit input: Primary clock
      .CLKIN2               (                   ),      // 1-bit input: Secondary clock
      .CLKINSEL             (1'b1               ),      // 1-bit input: Clock select, High=CLKIN1 Low=CLKIN2
      .DADDR                (7'h0               ),      // 7-bit input: DRP address
      .DCLK                 (1'b0               ),      // 1-bit input: DRP clock
      .DEN                  (1'b0               ),      // 1-bit input: DRP enable
      .DI                   (16'h0              ),      // 16-bit input: DRP data input
      .DWE                  (1'b0               ),      // 1-bit input: DRP write enable
      .PSCLK                (1'b0               ),      // 1-bit input: Phase shift clock
      .PSEN                 (1'b0               ),      // 1-bit input: Phase shift enable
      .PSINCDEC             (1'b0               ),      // 1-bit input: Phase shift increment/decrement
      .PWRDWN               (1'b0               ),      // 1-bit input: Power-down
      .RST                  (~rst_n             )       // 1-bit input: Reset
   );

endmodule

module oserdese3_rtl(
    input           CLKx2   ,
    input           CLK     ,
    input           CLKDIV  ,
    input           RST     ,
    input           D0      ,
    input           D1      ,
    input           D2      ,
    input           D3      ,
    input           D4      ,
    input           D5      ,
    input           D6      ,
    input           D7      ,
    input           T       ,
    output   reg    OQ      ,
    output          T_OUT
);

    reg dq_oe_pre;
    wire dq_valid_latch0,dq_valid_latch1,dq_valid_latch2;
    dff_pipe #( .DWIDTH(1)) u_dq_valid_latch0 ( .clk(CLKDIV), .rst_n(~RST), .en(1'b1), .din(T        ), .dout(dq_valid_latch0) );
    dff_pipe #( .DWIDTH(1)) u_dq_valid_latch1 ( .clk(CLKDIV), .rst_n(~RST), .en(1'b1), .din(dq_valid_latch0 ), .dout(dq_valid_latch1) );
    dff_pipe #( .DWIDTH(1)) u_dq_valid_latch2 ( .clk(CLKx2),   .rst_n(~RST), .en(1'b1), .din(T        ), .dout(dq_valid_latch2) );
    reg [2:0] cnt1;
    always@(posedge CLKx2 or posedge RST) begin
        if(RST)
            cnt1 <= 3'h0;
        else if((T != dq_valid_latch2) )
            cnt1 <= 3'h0;
        else
            cnt1 <= cnt1 + 1'b1;
    end
    always @(posedge CLKx2 or posedge RST) begin
        if(RST)
            dq_oe_pre <= 1'b1;
        else begin
            case(cnt1)
                3'd0: dq_oe_pre <= dq_valid_latch1;
                3'd1: dq_oe_pre <= dq_valid_latch1;
                3'd2: dq_oe_pre <= dq_valid_latch1;
                3'd3: dq_oe_pre <= dq_valid_latch1;
                3'd4: dq_oe_pre <= dq_valid_latch0;
                3'd5: dq_oe_pre <= dq_valid_latch0;
                3'd6: dq_oe_pre <= dq_valid_latch0;
                3'd7: dq_oe_pre <= dq_valid_latch1;
            endcase
        end
    end

    reg [7:0]   D_LATCH,D_LATCH1;

    always @(posedge CLKDIV or posedge RST) begin
        if (RST) begin
            D_LATCH <= 8'hff;
            D_LATCH1 <= 8'hff;
        end else if( ~T) begin
            D_LATCH <= {D0,D1,D2,D3,D4,D5,D6,D7};
            D_LATCH1 <= D_LATCH;
        end else begin
            D_LATCH <= 8'hff;
            D_LATCH1 <= D_LATCH;
        end

    end

    always @(posedge CLKx2 or posedge RST) begin
        if (RST) begin
            OQ <= 1'b0;
        end else begin
            case (cnt1) 
                3'b000: OQ <= D_LATCH1[3];
                3'b001: OQ <= D_LATCH1[2];
                3'b010: OQ <= D_LATCH1[1];
                3'b011: OQ <= D_LATCH1[0];
                3'b100: OQ <= D_LATCH[7];
                3'b101: OQ <= D_LATCH[6];
                3'b110: OQ <= D_LATCH[5];
                3'b111: OQ <= D_LATCH1[4];
            endcase
        end
    end

    assign T_OUT = dq_oe_pre;
    
endmodule

module oserdese3_inst#(
    parameter   DATA_WIDTH          =   8   ,
    parameter   INIT                =   1'b0,
    parameter   IS_CLKDIV_INVERTED  =   1'b0,
    parameter   IS_CLK_INVERTED     =   1'b0,
    parameter   IS_RST_INVERTED     =   1'b0
)(
    input           CLK     ,
    input           CLKDIV  ,
    input           RST     ,
    input           D0      ,
    input           D1      ,
    input           D2      ,
    input           D3      ,
    input           D4      ,
    input           D5      ,
    input           D6      ,
    input           D7      ,
    input           T       ,
    output          OQ      ,
    output          T_OUT
);

    OSERDESE3 #(
       .DATA_WIDTH          (DATA_WIDTH         ),    // Parallel Data Width (4-8)
       .INIT                (INIT               ),    // Initialization value of the OSERDES flip-flops
       .IS_CLKDIV_INVERTED  (IS_CLKDIV_INVERTED ),    // Optional inversion for CLKDIV
       .IS_CLK_INVERTED     (IS_CLK_INVERTED    ),    // Optional inversion for CLK
       .IS_RST_INVERTED     (IS_RST_INVERTED    ),    // Optional inversion for RST
       .SIM_DEVICE          ("ULTRASCALE_PLUS"  )  // Set the device version (ULTRASCALE, ULTRASCALE_PLUS, ULTRASCALE_PLUS_ES1,
                                  // ULTRASCALE_PLUS_ES2)
    )
    OSERDESE3_inst (
       .OQ      (OQ     ), // 1-bit output: Serial Output Data
       .T_OUT   (T_OUT  ), // 1-bit output: 3-state control output to IOB
       .CLK     (CLK    ), // 1-bit input: High-speed clock
       .CLKDIV  (CLKDIV ), // 1-bit input: Divided Clock
       .D       ({D7,D6,D5,D4,D3,D2,D1,D0}), // 8-bit input: Parallel Data Input
       .RST     (RST    ), // 1-bit input: Asynchronous Reset
       .T       (T      )  // 1-bit input: Tristate input from fabric
    );
endmodule

module iserdese3_rtl#(
    parameter DATA_WIDTH        =   8
)(
    input       CLKx2       ,
    input       CLK         ,
    input       CLKDIV      ,
    input       RST         ,
    input       D           ,
    output      Q0          ,
    output      Q1          ,
    output      Q2          ,
    output      Q3          ,
    output      Q4          ,
    output      Q5          ,
    output      Q6          ,
    output      Q7          
);

    reg [2:0] cnt;
    reg [7:0] D_LATCH;
    reg [7:0] Q;
    wire CLKDIV_LATCH;
    dff_pipe #( .DWIDTH(1)) u_CLKDIV_LATCH ( .clk(CLKx2), .rst_n(~RST), .en(1'b1), .din(CLKDIV), .dout(CLKDIV_LATCH) );
    always @(posedge CLKx2 or posedge RST) begin
        if (RST) begin
            cnt <= 3'b000;
            D_LATCH <= 8'b00000000;
        end else if(~CLKDIV_LATCH && CLKDIV) begin
            cnt <= 3'b000;
            D_LATCH[0] <= D;
        end else begin
            cnt <= cnt + 1'b1;
            D_LATCH <= {D_LATCH[6:0],D};
        end
    end

    always @(posedge CLKDIV or posedge RST) begin
        if (RST) begin
            Q <= 8'b00000000;
        end else begin
            Q <= {D_LATCH[6:0],D};
        end
    end

    assign Q0 = Q[7];
    assign Q1 = Q[6];
    assign Q2 = Q[5];
    assign Q3 = Q[4];
    assign Q4 = Q[3];
    assign Q5 = Q[2];
    assign Q6 = Q[1];
    assign Q7 = Q[0];

endmodule

module iserdese3_inst#(
    parameter DATA_WIDTH        =   8
)(
    input       CLK         ,
    input       CLKDIV      ,
    input       RST         ,
    input       D           ,
    output      Q0          ,
    output      Q1          ,
    output      Q2          ,
    output      Q3          ,
    output      Q4          ,
    output      Q5          ,
    output      Q6          ,
    output      Q7          
);

 ISERDESE3 #(
    .DATA_WIDTH(DATA_WIDTH),   // Parallel data width (4,8)
    .FIFO_ENABLE("FALSE"),     // Enables the use of the FIFO
    .FIFO_SYNC_MODE("FALSE"),  // Always set to FALSE. TRUE is reserved for later use.
    .IS_CLK_B_INVERTED(1'b1),  // Optional inversion for CLK_B
    .IS_CLK_INVERTED(1'b0),    // Optional inversion for CLK
    .IS_RST_INVERTED(1'b0),    // Optional inversion for RST
    .SIM_DEVICE("ULTRASCALE_PLUS")  // Set the device version (ULTRASCALE, ULTRASCALE_PLUS, ULTRASCALE_PLUS_ES1,
                               // ULTRASCALE_PLUS_ES2)
 )
 ISERDESE3_inst (
    .FIFO_EMPTY(FIFO_EMPTY),           // 1-bit output: FIFO empty flag
    .INTERNAL_DIVCLK(INTERNAL_DIVCLK), // 1-bit output: Internally divided down clock used when FIFO is
                                       // disabled (do not connect)

    .Q({Q7,Q6,Q5,Q4,Q3,Q2,Q1,Q0}),     // 8-bit registered output
    .CLK(CLK),                         // 1-bit input: High-speed clock
    .CLKDIV(CLKDIV),                   // 1-bit input: Divided Clock
    .CLK_B(CLK),                       // 1-bit input: Inversion of High-speed clock CLK
    .D(D),                             // 1-bit input: Serial Data Input
    .FIFO_RD_CLK(FIFO_RD_CLK),         // 1-bit input: FIFO read clock
    .FIFO_RD_EN(FIFO_RD_EN),           // 1-bit input: Enables reading the FIFO when asserted
    .RST(RST)                          // 1-bit input: Asynchronous Reset
 );
endmodule

module odelay3_inst#(
    parameter       DELAY_FORMAT    =     "COUNT",
    parameter       DELAY_TYPE      =     "FIXED",
    parameter       DELAY_VALUE     =     0      ,
    parameter       REFCLK_FREQ     =     300
)(
    input           CLK         ,
    input           RST         ,
    input   [8:0]   CNTVALUEIN  ,
    input           EN_VTC      ,
    input           LOAD        ,
    input           ODATAIN     ,
    output          DATAOUT     
);
    wire [8:0]      CNTVALUEOUT ;

    ODELAYE3 #(
        .CASCADE            ("NONE"),          // Cascade setting (MASTER, NONE, SLAVE_END, SLAVE_MIDDLE)
        .DELAY_FORMAT       (DELAY_FORMAT),     // (COUNT, TIME)
        .DELAY_TYPE         (DELAY_TYPE),      // Set the type of tap delay line (FIXED, VARIABLE, VAR_LOAD)
        .DELAY_VALUE        (DELAY_VALUE),           // Output delay tap setting
        .IS_CLK_INVERTED    (1'b0),    // Optional inversion for CLK
        .IS_RST_INVERTED    (1'b0),    // Optional inversion for RST
        .REFCLK_FREQUENCY   (REFCLK_FREQ),  // IDELAYCTRL clock input frequency in MHz (200.0-2667.0).
        .SIM_DEVICE         ("ULTRASCALE_PLUS"), // Set the device version (ULTRASCALE, ULTRASCALE_PLUS, ULTRASCALE_PLUS_ES1,
                                   // ULTRASCALE_PLUS_ES2)
        .UPDATE_MODE        ("ASYNC")      // Determines when updates to the delay will take effect (ASYNC, MANUAL, SYNC)
    )
    ODELAYE3_inst (
       .CASC_OUT(CASC_OUT),       // 1-bit output: Cascade delay output to IDELAY input cascade
       .CNTVALUEOUT(CNTVALUEOUT), // 9-bit output: Counter value output
       .DATAOUT(DATAOUT),         // 1-bit output: Delayed data from ODATAIN input port
       .CASC_IN(CASC_IN),         // 1-bit input: Cascade delay input from slave IDELAY CASCADE_OUT
       .CASC_RETURN(CASC_RETURN), // 1-bit input: Cascade delay returning from slave IDELAY DATAOUT
       .CE(CE),                   // 1-bit input: Active high enable increment/decrement input
       .CLK(CLK),                 // 1-bit input: Clock input
       .CNTVALUEIN(CNTVALUEIN),   // 9-bit input: Counter value input
       .EN_VTC(EN_VTC),           // 1-bit input: Keep delay constant over VT
       .INC(INC),                 // 1-bit input: Increment/Decrement tap delay input
       .LOAD(LOAD),               // 1-bit input: Load DELAY_VALUE input
       .ODATAIN(ODATAIN),         // 1-bit input: Data input
       .RST(RST)                  // 1-bit input: Asynchronous Reset to the DELAY_VALUE
    );
endmodule

module iobuf_dcien_inst(
    input   DCITERMDISABLE  ,
    input   IBUFDISABLE     ,
    input   I               ,
    input   T               ,
    inout   IO              ,
    output  O
);

    IOBUF_DCIEN #(
    //   .IS_CCIO("FALSE"),
       .SIM_DEVICE("ULTRASCALE")  // Must be set to "ULTRASCALE" 
    )
    IOBUF_DCIEN_inst (
       .O(O),                           // 1-bit output: Buffer output
       .DCITERMDISABLE(DCITERMDISABLE), // 1-bit input: DCI Termination Disable
       .I(I),                           // 1-bit input: Buffer input
       .IBUFDISABLE(IBUFDISABLE),       // 1-bit input: Buffer disable input, high=disable
       .IO(IO),                         // 1-bit inout: Buffer inout (connect directly to top-level port)
       .T(T)                            // 1-bit input: 3-state enable input
    );
endmodule

module iobufds_dcien_inst(
    input   DCITERMDISABLE  ,
    input   IBUFDISABLE     ,
    input   I               ,
    input   T               ,
    inout   IO              ,
    inout   IOB             ,
    output  O
);

    IOBUFDS_DCIEN #(
    //   .IS_CCIO("FALSE"),
       .SIM_DEVICE("ULTRASCALE")  // Must be set to "ULTRASCALE" 
    )
    IOBUFDS_DCIEN_inst (
       .O(O),                           // 1-bit output: Buffer output
       .DCITERMDISABLE(DCITERMDISABLE), // 1-bit input: DCI Termination Disable
       .I(I),                           // 1-bit input: Buffer input
       .IBUFDISABLE(IBUFDISABLE),       // 1-bit input: Buffer disable input, high=disable
       .IO(IO),                         // 1-bit inout: Diff_p inout (connect directly to top-level port)
       .IOB(IOB),                       // 1-bit inout: Diff_n inout (connect directly to top-level port)
       .T(T)                            // 1-bit input: 3-state enable input
    );
endmodule

module idelay3_inst#(
    parameter       DELAY_FORMAT    =     "COUNT",
    parameter       DELAY_TYPE      =     "FIXED",
    parameter       DELAY_VALUE     =     0      ,
    parameter       REFCLK_FREQ     =     300
)(
    input           CLK         ,
    input           RST         ,
    input   [8:0]   CNTVALUEIN  ,
    input           EN_VTC      ,
    input           LOAD        ,
    input           DATAIN      ,   // form logic
    input           IDATAIN     ,   // from iobuf
    output          DATAOUT     );

    wire [8:0]      CNTVALUEOUT ;

    IDELAYE3 #(
       .CASCADE("NONE"),          // Cascade setting (MASTER, NONE, SLAVE_END, SLAVE_MIDDLE)
       .DELAY_FORMAT(DELAY_FORMAT),     // Units of the DELAY_VALUE (COUNT, TIME)
       .DELAY_SRC("IDATAIN"),     // Delay input (DATAIN, IDATAIN)
       .DELAY_TYPE(DELAY_TYPE),      // Set the type of tap delay line (FIXED, VARIABLE, VAR_LOAD)
       .DELAY_VALUE(DELAY_VALUE),           // Input delay value setting
       .IS_CLK_INVERTED(1'b0),    // Optional inversion for CLK
       .IS_RST_INVERTED(1'b0),    // Optional inversion for RST
       .REFCLK_FREQUENCY(REFCLK_FREQ),  // IDELAYCTRL clock input frequency in MHz (200.0-2667.0)
       .SIM_DEVICE("ULTRASCALE_PLUS"), // Set the device version (ULTRASCALE, ULTRASCALE_PLUS, ULTRASCALE_PLUS_ES1,
                                  // ULTRASCALE_PLUS_ES2)
       .UPDATE_MODE("ASYNC")      // Determines when updates to the delay will take effect (ASYNC, MANUAL, SYNC)
    )
    IDELAYE3_inst (
       .CASC_OUT(CASC_OUT),       // 1-bit output: Cascade delay output to ODELAY input cascade
       .CNTVALUEOUT(CNTVALUEOUT), // 9-bit output: Counter value output
       .DATAOUT(DATAOUT),         // 1-bit output: Delayed data output
       .CASC_IN(CASC_IN),         // 1-bit input: Cascade delay input from slave ODELAY CASCADE_OUT
       .CASC_RETURN(CASC_RETURN), // 1-bit input: Cascade delay returning from slave ODELAY DATAOUT
       .CE(CE),                   // 1-bit input: Active high enable increment/decrement input
       .CLK(CLK),                 // 1-bit input: Clock input
       .CNTVALUEIN(CNTVALUEIN),   // 9-bit input: Counter value input
       .DATAIN(DATAIN),           // 1-bit input: Data input from the logic
       .EN_VTC(EN_VTC),           // 1-bit input: Keep delay constant over VT
       .IDATAIN(IDATAIN),         // 1-bit input: Data input from the IOBUF
       .INC(INC),                 // 1-bit input: Increment / Decrement tap delay input
       .LOAD(LOAD),               // 1-bit input: Load DELAY_VALUE input
       .RST(RST)                  // 1-bit input: Asynchronous Reset to the DELAY_VALUE
    );
endmodule