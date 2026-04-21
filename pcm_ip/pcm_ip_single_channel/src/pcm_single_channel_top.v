// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-09-29
// version: 1.0
// description: use one top and ckgen as single channel top
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-10-10  | first version
// --------------------------------------------------------------------------

module pcm_whole_top#(
    parameter           DATA_WIDTH  = 64,
    parameter           DQS_WIDTH   = DATA_WIDTH/8,
    parameter           SYSCLK_FREQ = 37500000  ,  // Hz 
    parameter           AXIL_DATA_WIDTH = 32,
    parameter           AXIL_ADDR_WIDTH = 5
)(
// Clock & reset
    input                               clk_in1_p          ,
    input                               clk_in1_n          ,
    input                               pl_rstn            ,
    input                               axi_clk            ,

    output                              ack_interrupt      ,
// AXI-Stream 0
    input              [  63:0]         axi_rx_tdata       ,
    input              [   7:0]         axi_rx_tkeep       ,
    input                               axi_rx_tlast       ,
    output                              axi_rx_tready      ,
    input                               axi_rx_tvalid      ,
    output             [  63:0]         axi_tx_tdata       ,
    output             [   7:0]         axi_tx_tkeep       ,
    output                              axi_tx_tlast       ,
    input                               axi_tx_tready      ,
    output                              axi_tx_tvalid      ,
// AXI-Lite 0
    input   [AXIL_ADDR_WIDTH-1:0]       axil0_awaddr ,
    input   [2:0]                       axil0_awprot ,
    input                               axil0_awvalid,
    output                              axil0_awready,
    input   [AXIL_DATA_WIDTH-1:0]       axil0_wdata  ,
    input   [(AXIL_DATA_WIDTH/8)-1:0]   axil0_wstrb  ,
    input                               axil0_wvalid ,
    output                              axil0_wready ,
    output  [1:0]                       axil0_bresp  ,
    output                              axil0_bvalid ,
    input                               axil0_bready ,
    input   [AXIL_ADDR_WIDTH-1:0]       axil0_araddr ,
    input   [2:0]                       axil0_arprot ,
    input                               axil0_arvalid,
    output                              axil0_arready,
    output  [AXIL_DATA_WIDTH-1:0]       axil0_rdata  ,
    output  [1:0]                       axil0_rresp  ,
    output                              axil0_rvalid ,
    input                               axil0_rready ,
// PCM channel common
    output                              VPSH_EN     ,
    output                              VPH_EN      ,
    output                              VNH_EN      ,
    input                               ALERT_N     ,
    output                              PCM_RESET   ,
    output                              PCM_ODT     ,
    output                              PCM_WAKE    ,
// PCM channel 0             
    output                              CKE_0       ,
    output                              CK_t_0      ,
    output                              CK_c_0      ,
    output  [5:0]                       CA_0        ,
    output  [0:0]                       CS_n_0      ,
    inout   [7:0]                       DQ_0        ,
    inout   [0:0]                       DQS_T_0     ,
    inout   [0:0]                       DQS_C_0     ,
    inout                               DBI_DM_n_0  
);


ckgen_rst #(
    .SYSCLK_FREQ 	    (SYSCLK_FREQ  )
) u_ckgen_rst(
    .clk_in1_p      	(clk_in1_p       ),
    .clk_in1_n      	(clk_in1_n       ),
    .por_rstn       	(pl_rstn         ),
    .pl_rstn        	(pl_rstn         ),
    .axi_clk        	(axi_clk         ),
    .sys_clk        	(sys_clk         ),
    .tx_clk         	(tx_clk          ),
    .rx_clk         	(rx_clk          ),
    .pcm_clk        	(pcm_clk         ),
    .pcm_clkx2      	(pcm_clkx2       ),
    .dcl_ref_clk    	(dcl_ref_clk     ),
    .sys_rstn       	(sys_rstn        ),
    .tx_rstn        	(tx_rstn         ),
    .rx_rstn        	(rx_rstn         ),
    .axi_rstn       	(axi_rstn        ),
    .dcl_rstn       	(dcl_rstn        ),
    .IDELAYCTRL_RDY 	(IDELAYCTRL_RDY  )
);


pcm_top #(
    .DATA_WIDTH      	(DATA_WIDTH      ),
    .DQS_WIDTH       	(DQS_WIDTH       ),
    .STRB_WIDTH      	(8               ),
    .SYSCLK_FREQ     	(SYSCLK_FREQ     ),
    .AXIL_DATA_WIDTH 	(AXIL_DATA_WIDTH ),
    .AXIL_ADDR_WIDTH 	(AXIL_ADDR_WIDTH )
) pcm_top_0(
    .sys_clk        	(sys_clk         ),
    .tx_clk         	(tx_clk          ),
    .rx_clk         	(rx_clk          ),
    .pcm_clk        	(pcm_clk         ),
    .pcm_clkx2      	(pcm_clkx2       ),
    .dcl_ref_clk    	(dcl_ref_clk     ),
    .sys_rstn       	(sys_rstn        ),
    .tx_rstn        	(tx_rstn         ),
    .rx_rstn        	(rx_rstn         ),
    .axi_rstn       	(axi_rstn        ),
    .dcl_rstn       	(dcl_rstn        ),
    .IDELAYCTRL_RDY 	(IDELAYCTRL_RDY  ),
    .axi_clk        	(axi_clk         ),

    .ack_interrupt      (ack_interrupt   ),

    .axi_rx_tdata       (axi_rx_tdata    ),
    .axi_rx_tkeep       (axi_rx_tkeep    ),
    .axi_rx_tlast       (axi_rx_tlast    ),
    .axi_rx_tready      (axi_rx_tready   ),
    .axi_rx_tvalid      (axi_rx_tvalid   ),
    .axi_tx_tdata       (axi_tx_tdata    ),
    .axi_tx_tkeep       (axi_tx_tkeep    ),
    .axi_tx_tlast       (axi_tx_tlast    ),
    .axi_tx_tready      (axi_tx_tready   ),
    .axi_tx_tvalid      (axi_tx_tvalid   ),
    
    .axil_awaddr    	(axil0_awaddr    ),
    .axil_awprot    	(axil0_awprot    ),
    .axil_awvalid   	(axil0_awvalid   ),
    .axil_awready   	(axil0_awready   ),
    .axil_wdata     	(axil0_wdata     ),
    .axil_wstrb     	(axil0_wstrb     ),
    .axil_wvalid    	(axil0_wvalid    ),
    .axil_wready    	(axil0_wready    ),
    .axil_bresp     	(axil0_bresp     ),
    .axil_bvalid    	(axil0_bvalid    ),
    .axil_bready    	(axil0_bready    ),
    .axil_araddr    	(axil0_araddr    ),
    .axil_arprot    	(axil0_arprot    ),
    .axil_arvalid   	(axil0_arvalid   ),
    .axil_arready   	(axil0_arready   ),
    .axil_rdata     	(axil0_rdata     ),
    .axil_rresp     	(axil0_rresp     ),
    .axil_rvalid    	(axil0_rvalid    ),
    .axil_rready    	(axil0_rready    ),
    
    .VPSH_EN        	(VPSH_EN         ),
    .VPH_EN         	(VPH_EN          ),
    .VNH_EN         	(VNH_EN          ),
    .ALERT_N        	(ALERT_N         ),
    .PCM_RESET      	(PCM_RESET       ),
    .CKE            	(CKE_0           ),
    .CK_t           	(CK_t_0          ),
    .CK_c           	(CK_c_0          ),
    .CA             	(CA_0            ),
    .CS_n           	(CS_n_0          ),
    .DQ             	(DQ_0            ),
    .DQS_T          	(DQS_T_0         ),
    .DQS_C          	(DQS_C_0         ),
    .PCM_ODT        	(PCM_ODT         ),
    .DBI_DM_n       	(DBI_DM_n_0      ),
    .PCM_WAKE       	(PCM_WAKE        )
);



endmodule