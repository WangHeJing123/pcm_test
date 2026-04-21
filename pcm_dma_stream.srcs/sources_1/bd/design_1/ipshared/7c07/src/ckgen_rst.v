// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-06-06
// version: 1.0
// description: include all clk/reset management 
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-06-06  | first version
// 2.0      | 2025-08-07  | add axi_clk and axi_rstn, used for axi interface
// --------------------------------------------------------------------------
module ckgen_rst#(
    parameter       SYSCLK_FREQ = 25000000
)(
    input           clk_in1_p       ,  // 200M
    input           clk_in1_n       ,  // 200M
    input           por_rstn        ,
    input           pl_rstn         ,
    input           axi_clk         ,

    output          eth_clk         , // 125M
    output          eth_ref_clk     , // 200M
    output          sys_clk         ,
    output          tx_clk          , // = sys_clk
    output          rx_clk          ,
    output          pcm_clk         ,
    output          pcm_clkx2       ,
    output          pcm_clkx4       , 
    output          dcl_ref_clk     , // 300M
    output          sys_rstn        ,
    output          tx_rstn         ,
    output          rx_rstn         ,
    output          axi_rstn        ,
    output          dcl_rstn        ,
    output          IDELAYCTRL_RDY
);

    wire clk_in;
    IBUFDS clkin_ibufds (.O  (clk_in), .I  (clk_in1_p), .IB (clk_in1_n));

    `ifdef ETH_IF
    ethclk_gen u_ethclk_gen (
        .clk_out1   (eth_clk    ), // 125M
        .reset      (~por_rstn  ), // input reset
        .locked     (locked1    ), // output locked
        .clk_in1    (clk_in     )
    ); 
    `else
    assign eth_clk = 1'b0;
    assign locked1 = 1'b1;
    `endif

    wire            CLKOUT0         ;
    wire            CLKOUT1         ;
    wire            CLKOUT2         ;
    wire            CLKOUT3         ;
    wire            CLKOUT4         ;
    wire            locked          ;

    localparam CLKIN1_PERIOD       = 5.000 ; // 200MHz
    localparam CLKFBOUT_MULT_F     =
        (SYSCLK_FREQ == 93_750_000 ) ? 5.625 :
        (SYSCLK_FREQ == 87_500_000 ) ? 5.250 :
        (SYSCLK_FREQ == 81_250_000 ) ? 4.875 : 
        (SYSCLK_FREQ == 68_750_000 ) ? 4.125 : 
        (SYSCLK_FREQ == 62_500_000 ) ? 7.500 :
        (SYSCLK_FREQ == 56_250_000 ) ? 5.625 :
        (SYSCLK_FREQ == 52_500_000 ) ? 5.250 :
        (SYSCLK_FREQ == 48_750_000 ) ? 4.875 :
        (SYSCLK_FREQ == 45_000_000 ) ? 4.500 :
        (SYSCLK_FREQ == 43_750_000 ) ? 5.250 :
        (SYSCLK_FREQ == 41_250_000 ) ? 4.125 :           // M
        (SYSCLK_FREQ == 35_325_000 ) ? 7.125 :           // M
        (SYSCLK_FREQ == 33_750_000 ) ? 6.750 :           // M
        (SYSCLK_FREQ == 31_250_000 ) ? 5.625 :           //
        (SYSCLK_FREQ == 30_000_000 ) ? 6.000 : 6.000 ;   // 1200M
    localparam DIVCLK_DIVIDE       = 1 ;
    localparam CLKOUT0_DIVIDE_F    =
        (SYSCLK_FREQ == 93_750_000 ) ? 3.750 :
        (SYSCLK_FREQ == 87_500_000 ) ? 3.500 :
        (SYSCLK_FREQ == 81_250_000 ) ? 3.250 : 
        (SYSCLK_FREQ == 68_750_000 ) ? 2.750 :
        (SYSCLK_FREQ == 62_500_000 ) ? 5.000 :
        (SYSCLK_FREQ == 56_250_000 ) ? 3.750 : 
        (SYSCLK_FREQ == 52_500_000 ) ? 3.500 :
        (SYSCLK_FREQ == 48_750_000 ) ? 3.250 :
        (SYSCLK_FREQ == 45_000_000 ) ? 3.000:
        (SYSCLK_FREQ == 43_750_000 ) ? 3.500:
        (SYSCLK_FREQ == 41_250_000 ) ? 2.750:
        (SYSCLK_FREQ == 35_325_000 ) ? 4.750:
        (SYSCLK_FREQ == 33_750_000 ) ? 4.500:
        (SYSCLK_FREQ == 31_250_000 ) ? 3.750:
        (SYSCLK_FREQ == 30_000_000 ) ? 4.000: 4.000  ; // 300MHz

    localparam CLKOUT1_DIVIDE      =
        (SYSCLK_FREQ == 100_000_000 ) ? 3   :          // 400MHz
        (SYSCLK_FREQ ==  93_750_000 ) ? 3   :          // 375MHz
        (SYSCLK_FREQ ==  87_500_000 ) ? 3   :          // 350MHz
        (SYSCLK_FREQ ==  81_250_000 ) ? 3   :          // 325MHz
        (SYSCLK_FREQ ==  75_000_000 ) ? 4   :          // 300MHz
        (SYSCLK_FREQ ==  68_750_000 ) ? 3   :          // 275MHz
        (SYSCLK_FREQ ==  62_500_000 ) ? 6   :          // 250MHz
        (SYSCLK_FREQ ==  60_000_000 ) ? 5   :          // 240MHz
        (SYSCLK_FREQ ==  56_250_000 ) ? 5   :          // 225MHz
        (SYSCLK_FREQ ==  52_500_000 ) ? 5   :          // 210MHz
        (SYSCLK_FREQ ==  50_000_000 ) ? 6   :          // 200MHz
        (SYSCLK_FREQ ==  48_750_000 ) ? 5   :          // 195MHz
        (SYSCLK_FREQ ==  45_000_000 ) ? 5   :          // 180MHz
        (SYSCLK_FREQ ==  43_750_000 ) ? 6   :          // 175MHz
        (SYSCLK_FREQ ==  41_250_000 ) ? 5   :          // 165MHz
        (SYSCLK_FREQ ==  37_500_000 ) ? 8   :          // 150Mhz
        (SYSCLK_FREQ ==  35_325_000 ) ? 10  :          // 142.5Mhz
        (SYSCLK_FREQ ==  33_750_000 ) ? 10  :          // 135Mhz
        (SYSCLK_FREQ ==  31_250_000 ) ? 9   :          // 125Mhz
        (SYSCLK_FREQ ==  30_000_000 ) ? 10  :          // 120Mhz
        (SYSCLK_FREQ ==  25_000_000 ) ? 12  : 12 ;     // 100Mhz

    localparam CLKOUT2_DIVIDE      = 4; 
    localparam CLKOUT3_DIVIDE      = 6     ; // no use

    mmcm4_adv_inst#(
        .CLKIN1_PERIOD       (CLKIN1_PERIOD       ),
        .CLKFBOUT_MULT_F     (CLKFBOUT_MULT_F     ),
        .DIVCLK_DIVIDE       (DIVCLK_DIVIDE       ),
        .CLKOUT0_DIVIDE_F    (CLKOUT0_DIVIDE_F    ),
        .CLKOUT1_DIVIDE      (CLKOUT1_DIVIDE      ),
        .CLKOUT2_DIVIDE      (CLKOUT2_DIVIDE      ),
        .CLKOUT3_DIVIDE      (CLKOUT3_DIVIDE      )
    ) u_mmcm4_adv_inst(
        .ref_clk  	         (clk_in       ),
        .rst_n    	         (por_rstn     ),
        .CLKOUT0  	         (CLKOUT0      ),
        .CLKOUT1  	         (CLKOUT1      ),
        .CLKOUT2  	         (CLKOUT2      ),
        .CLKOUT3  	         (CLKOUT3      ),
        .locked   	         (locked2       )
    );
    
    BUFG ethrefclk_buf  (.I (CLKOUT0 ),    .O(dcl_ref_clk));
    BUFG pcmclk_buf     (.I (CLKOUT1 ),    .O(pcm_clk    )); 
    BUFG pcmclkx2_buf     (.I (CLKOUT2 ),    .O(pcm_clkx2  )); 
    assign pcm_clkx4 = 1'b0;

    BUFGCE_DIV #( .BUFGCE_DIVIDE(4))  u_sys_clk_div ( .CE(1'b1), .CLR(~sys_rstn), .I(CLKOUT1), .O(sys_clk) ); 

assign tx_clk = sys_clk;
assign rx_clk = sys_clk;

//-------------------------------- reset process --------------------------------

IDELAYCTRL #(
  .SIM_DEVICE("ULTRASCALE")  // Must be set to "ULTRASCALE" 
)
IDELAYCTRL_inst (
   .RDY(IDELAYCTRL_RDY),       // 1-bit output: Ready output
   .REFCLK(dcl_ref_clk), // 1-bit input: Reference clock input
   .RST(~dcl_rstn)        // 1-bit input: Active high reset input. Asynchronous assert, synchronous deassert to
                    // REFCLK.
);

wire pll_rstn;
assign pll_rstn = locked1 & locked2;
assign sys_rstn = pll_rstn & por_rstn & pl_rstn;

// async reset and sync relase
reg rx_rstn_d0,rx_rstn_d1;
reg tx_rstn_d0,tx_rstn_d1;
reg axi_rstn_d0,axi_rstn_d1;
reg dcl_rstn_d0,dcl_rstn_d1;

always @(posedge rx_clk or negedge sys_rstn) begin
  if(~sys_rstn) begin
    rx_rstn_d0 <= 1'b0;
    rx_rstn_d1 <= 1'b0;
  end else begin
    rx_rstn_d0 <= sys_rstn;
    rx_rstn_d1 <= rx_rstn_d0;
  end
end

always @(posedge tx_clk or negedge sys_rstn) begin
  if(~sys_rstn) begin
    tx_rstn_d0 <= 1'b0;
    tx_rstn_d1 <= 1'b0;
  end else begin
    tx_rstn_d0 <= sys_rstn;
    tx_rstn_d1 <= tx_rstn_d0;
  end
end

always @(posedge axi_clk or negedge sys_rstn) begin
  if(~sys_rstn) begin
    axi_rstn_d0 <= 1'b0;
    axi_rstn_d1 <= 1'b0;
  end else begin
    axi_rstn_d0 <= sys_rstn;
    axi_rstn_d1 <= axi_rstn_d0;
  end
end

always @(posedge dcl_ref_clk or negedge sys_rstn) begin
    if(~sys_rstn) begin
      dcl_rstn_d0 <= 1'b0;
      dcl_rstn_d1 <= 1'b0;
    end else begin
      dcl_rstn_d0 <= sys_rstn;
      dcl_rstn_d1 <= dcl_rstn_d0;
    end
end

assign rx_rstn = rx_rstn_d1;
assign tx_rstn = tx_rstn_d1;
assign axi_rstn = axi_rstn_d1;
assign dcl_rstn = dcl_rstn_d1;


endmodule