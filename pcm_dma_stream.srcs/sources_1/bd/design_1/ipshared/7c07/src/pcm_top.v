    `timescale 1ns/1ps
    
    module pcm_top#(
        parameter           DATA_WIDTH  = 64,
        parameter           DQS_WIDTH   = DATA_WIDTH/8,
        parameter           STRB_WIDTH  = 8,

        //! parameter           SYSCLK_FREQ = 40625000  ,  // Hz 
        //! parameter           SYSCLK_FREQ = 38437500  ,  // Hz 
        parameter           SYSCLK_FREQ = 37500000  ,  // Hz 
        //! parameter           SYSCLK_FREQ = 36562500  ,  // Hz 
        //! parameter           SYSCLK_FREQ = 35937500  ,  // Hz 
        //! parameter           SYSCLK_FREQ = 35325000  ,  // Hz 
        //! parameter           SYSCLK_FREQ = 34687500  ,  // Hz 
        //! parameter           SYSCLK_FREQ = 33750000  ,  // Hz 
        //! parameter           SYSCLK_FREQ = 32812500  ,  // Hz 
        //! parameter           SYSCLK_FREQ = 31250000  ,  // Hz 
        //! parameter           SYSCLK_FREQ = 30000000  ,  // Hz 
        //! parameter           SYSCLK_FREQ = 25000000  ,  // Hz 

        parameter           AXIL_DATA_WIDTH = 32,
        parameter           AXIL_ADDR_WIDTH = 5,
        parameter           AXIF_ID_WIDTH   = 8,
        parameter           AXIF_DATA_WIDTH = 64,
        parameter           AXIF_ADDR_WIDTH = 32,
        parameter           AXIF_STRB_WIDTH = AXIF_DATA_WIDTH/8
    )(
        // ckgen rst
        input                               sys_clk         ,
        input                               axi_clk         ,
        input                               tx_clk          , // = sys_clk
        input                               rx_clk          ,
        input                               pcm_clk         ,
        input                               pcm_clkx2       ,
        input                               dcl_ref_clk     , // 300M
        input                               sys_rstn        ,
        input                               tx_rstn         ,
        input                               rx_rstn         ,
        input                               axi_rstn        ,
        input                               dcl_rstn        ,
        input                               IDELAYCTRL_RDY  ,
        output                              ack_interrupt   ,

        //------------ axistream interface ----------
        input              [  63:0]         axi_rx_tdata     ,
        input              [   7:0]         axi_rx_tkeep     ,
        input                               axi_rx_tlast     ,
        output                              axi_rx_tready    ,
        input                               axi_rx_tvalid    ,
        output             [  63:0]         axi_tx_tdata     ,
        output             [   7:0]         axi_tx_tkeep     ,
        output                              axi_tx_tlast     ,
        input                               axi_tx_tready    ,
        output                              axi_tx_tvalid    ,
        //------------ axil interface ----------
        input   [AXIL_ADDR_WIDTH-1:0]       axil_awaddr ,
        input   [2:0]                       axil_awprot ,
        input                               axil_awvalid,
        output                              axil_awready,
        input   [AXIL_DATA_WIDTH-1:0]       axil_wdata  ,
        input   [(AXIL_DATA_WIDTH/8)-1:0]   axil_wstrb  ,
        input                               axil_wvalid ,
        output                              axil_wready ,
        output  [1:0]                       axil_bresp  ,
        output                              axil_bvalid ,
        input                               axil_bready ,
        input   [AXIL_ADDR_WIDTH-1:0]       axil_araddr ,
        input   [2:0]                       axil_arprot ,
        input                               axil_arvalid,
        output                              axil_arready,
        output  [AXIL_DATA_WIDTH-1:0]       axil_rdata  ,
        output  [1:0]                       axil_rresp  ,
        output                              axil_rvalid ,
        input                               axil_rready ,
        //------------- power ctrl -------------
        //output              VDD_EN      ,
        output              VPSH_EN     ,
        output              VPH_EN      ,
        output              VNH_EN      ,
        //------------ PCM interface -----------
        input               ALERT_N     ,
        output              PCM_RESET   ,
        output              CKE         ,
        output              CK_t        ,
        output              CK_c        ,
        output  [5:0]       CA          ,
        output  [0:0]       CS_n        ,
        inout   [7:0]       DQ          ,
        inout   [0:0]       DQS_T       ,
        inout   [0:0]       DQS_C       ,
        output              PCM_ODT     ,
        inout               DBI_DM_n    ,
        output              PCM_WAKE
    );

    // axi lite interface register
    wire                    fwr_en    ;
    wire                    rfw_en    ;
    wire                    sw_rst    ;
    wire                    wfifo_flush;
    wire                    rfifo_flush;

    // read control signal
    wire [28:0]             pcm_rd_addr;
    wire                    pcm_rfifo_rden;
    wire                    pcm_rfifo_rvalid;
    wire                    pcm_rfifo_empty;
    wire [DATA_WIDTH-1:0]   pcm_rfifo_rdata;

    // main_ctrl interface
    wire [DATA_WIDTH-1:0]   pcm_data;
    wire                    pcm_data_vld;
    wire [7:0]              rx_cmd;
    wire                    rx_cmd_ready;
    wire                    rx_cmd_vld;
    wire [28:0]             rx_addr;
    wire [28:0]             rx_len;

    wire [3:0]              bn;
    wire                    mrs_req,mrr_req;
    wire [28:0]             mrs_addr,mrr_addr;
    wire [15:0]             mrs_data;
    wire                    ca_trans_done;            // one CA cmd trans done
    wire                    zqcl_req,setid_req,selid_req;
    wire                    cmd_ack;
    wire                    nwr_req,rfw_req,fwr_req,vwr_req,bwr_req;
    wire [28:0]             pcm_wr_addr;
    wire [DATA_WIDTH-1:0]   pcm_wr_data;
    wire                    pcm_wr_data_vld,wfifo_full;
    wire                    nrd_req,vrd_req,brd_req;
    wire                    cstm_req,catm_req,wltm_req,rdptm_req,dqrdtm_req,dqwrtm_req,dqvftm_req;
    wire                    cstm_ack,catm_ack,wltm_ack,rdptm_ack,dqrdtm_ack,dqwrtm_ack,dqvftm_ack;
    wire                    pwrup_req,pwrdown_req;

    // output declaration of module pwr_ctrl
    wire                    pcm_ready;
    wire                    alert;

    dff_pipe #( .DWIDTH(1)) u_alertn ( .clk(sys_clk), .rst_n(sys_rstn), .en(1'b1), .din(ALERT_N), .dout(alert) );

    axi_lite_interface #(
    .SYSCLK_FREQ                       (SYSCLK_FREQ               ),
    .C_S_AXI_DATA_WIDTH                (AXIL_DATA_WIDTH           ),
    .C_S_AXI_ADDR_WIDTH                (AXIL_ADDR_WIDTH           ) 
    ) u_axi_lite_interface(
    .S_AXI_ACLK                        (axi_clk                   ),
    .S_AXI_ARESETN                     (axi_rstn                  ),
    .sys_clk                           (sys_clk                   ),
    .sys_rstn                          (sys_rstn                  ),
    .S_AXI_AWADDR                      (axil_awaddr               ),
    .S_AXI_AWPROT                      (axil_awprot               ),
    .S_AXI_AWVALID                     (axil_awvalid              ),
    .S_AXI_AWREADY                     (axil_awready              ),
    .S_AXI_WDATA                       (axil_wdata                ),
    .S_AXI_WSTRB                       (axil_wstrb                ),
    .S_AXI_WVALID                      (axil_wvalid               ),
    .S_AXI_WREADY                      (axil_wready               ),
    .S_AXI_BRESP                       (axil_bresp                ),
    .S_AXI_BVALID                      (axil_bvalid               ),
    .S_AXI_BREADY                      (axil_bready               ),
    .S_AXI_ARADDR                      (axil_araddr               ),
    .S_AXI_ARPROT                      (axil_arprot               ),
    .S_AXI_ARVALID                     (axil_arvalid              ),
    .S_AXI_ARREADY                     (axil_arready              ),
    .S_AXI_RDATA                       (axil_rdata                ),
    .S_AXI_RRESP                       (axil_rresp                ),
    .S_AXI_RVALID                      (axil_rvalid               ),
    .S_AXI_RREADY                      (axil_rready               ),

    .fwr_en                            (fwr_en                    ),
    .sys_cmd                           (rx_cmd                    ),
    .sys_addr                          (rx_addr                   ),
    .sys_len                           (rx_len                    ),
    .sys_cmd_vld                       (rx_cmd_vld                ),
    .sys_cmd_ready                     (rx_cmd_ready              ),
    .ack_interrupt                     (ack_interrupt             ),
    .sw_rst                            (sw_rst                    ),
    .wfifo_flush                       (wfifo_flush               ),
    .rfifo_flush                       (rfifo_flush               ) 
    );

    pcm_main_ctrl #(
    .SYSCLK_FREQ                       (SYSCLK_FREQ               ),
    .DATA_WIDTH                        (DATA_WIDTH                ),
    .DQS_WIDTH                         (DQS_WIDTH                 ),
    .STRB_WIDTH                        (STRB_WIDTH                ) 
    )u_pcm_main_ctrl(
    .clk                               (sys_clk                   ),
    .axi_clk                           (axi_clk                   ),
    .axi_rstn                          (axi_rstn                  ),
    .reset_n                           (sys_rstn                  ),
    .IDELAYCTRL_RDY                    (IDELAYCTRL_RDY            ),

    .axi_rx_tdata                      (axi_rx_tdata              ),
    .axi_rx_tkeep                      (axi_rx_tkeep              ),
    .axi_rx_tlast                      (axi_rx_tlast              ),
    .axi_rx_tready                     (axi_rx_tready             ),
    .axi_rx_tvalid                     (axi_rx_tvalid             ),
    .axi_tx_tdata                      (axi_tx_tdata              ),
    .axi_tx_tkeep                      (axi_tx_tkeep              ),
    .axi_tx_tlast                      (axi_tx_tlast              ),
    .axi_tx_tready                     (axi_tx_tready             ),
    .axi_tx_tvalid                     (axi_tx_tvalid             ),

    .pcm_wr_data                       (pcm_wr_data               ),
    .pcm_wr_data_vld                   (pcm_wr_data_vld           ),
    .wfifo_full                        (wfifo_full                ),

    .rfifo_rden                        (pcm_rfifo_rden            ),
    .rfifo_rdata                       (pcm_rfifo_rdata           ),
    .rfifo_rvalid                      (pcm_rfifo_rvalid          ),
    .rfifo_empty                       (pcm_rfifo_empty           ),

    .rx_addr                           (rx_addr                   ),
    .rx_len                            (rx_len                    ),
    .rx_cmd                            (rx_cmd                    ),
    .rx_cmd_vld                        (rx_cmd_vld                ),
    .rx_cmd_ready                      (rx_cmd_ready              ),
    .ack_interrupt                     (ack_interrupt             ),
    
    .fwr_en                            (fwr_en                    ),

    .mrs_req                           (mrs_req                   ),
    .mrs_addr                          (mrs_addr                  ),
    .mrs_data                          (mrs_data                  ),
    .mrr_req                           (mrr_req                   ),
    .mrr_addr                          (mrr_addr                  ),
    .trans_done                        (ca_trans_done             ),
    .zqcl_req                          (zqcl_req                  ),
    .setid_req                         (setid_req                 ),
    .selid_req                         (selid_req                 ),
    .cmd_ack                           (cmd_ack                   ),
    .nwr_req                           (nwr_req                   ),
    .rfw_req                           (rfw_req                   ),
    .fwr_req                           (fwr_req                   ),
    .vwr_req                           (vwr_req                   ),
    .bwr_req                           (bwr_req                   ),
    .pcm_wr_addr                       (pcm_wr_addr               ),
    .nrd_req                           (nrd_req                   ),
    .vrd_req                           (vrd_req                   ),
    .brd_req                           (brd_req                   ),
    .pcm_rd_addr                       (pcm_rd_addr               ),
    .bn                                (bn                        ),

        // to pwr_ctrl
    .pwrup_req                         (pwrup_req                 ),
    .pwrup_ack                         (pcm_ready                 ),
    .pwrdown_req                       (pwrdown_req               ),
    .pwrdown_ack                       (~pcm_ready                ),
        // to training mode
    .cstm_req                          (cstm_req                  ),
    .cstm_ack                          (cstm_ack                  ),
    .catm_req                          (catm_req                  ),
    .catm_ack                          (catm_ack                  ),
    .wltm_req                          (wltm_req                  ),
    .wltm_ack                          (wltm_ack                  ),
    .rdptm_req                         (rdptm_req                 ),
    .rdptm_ack                         (rdptm_ack                 ),
    .dqrdtm_req                        (dqrdtm_req                ),
    .dqrdtm_ack                        (dqrdtm_ack                ),
    .dqwrtm_req                        (dqwrtm_req                ),
    .dqwrtm_ack                        (dqwrtm_ack                ),
    .PCM_ODT                           (PCM_ODT                   ),
    .PCM_WAKE                          (PCM_WAKE                  ) 
    );

    wr_train_top #(
    .DATA_WIDTH                        (DATA_WIDTH                ),
    .DQS_WIDTH                         (DQS_WIDTH                 ),
    .STRB_WIDTH                        (STRB_WIDTH                ),
    .SYSCLK_FREQ                       (SYSCLK_FREQ               ) 
    )u_wr_train_top(
    .pcm_clk                           (pcm_clk                   ),// tCK
    .pcm_clk_x2                        (pcm_clkx2                 ),
    .sys_clk                           (sys_clk                   ),
    .dcl_ref_clk                       (dcl_ref_clk               ),// delay ctrl refclk 300M
    .rst_n                             (sys_rstn                  ),
    .dcl_rstn                          (dcl_rstn                  ),
    .axi_clk                           (axi_clk                   ),
    .axi_rstn                          (axi_rstn                  ),
    .wfifo_flush                       (wfifo_flush               ),
    .rfifo_flush                       (rfifo_flush               ),
    .mrr_req                           (mrr_req                   ),
    .mrs_req                           (mrs_req                   ),
    .nwr_req                           (nwr_req                   ),
    .fwr_en                            (fwr_en                    ),
    .vwr_req                           (vwr_req                   ),
    .bwr_req                           (bwr_req                   ),
    .rfw_req                           (rfw_req                   ),
    .nrd_req                           (nrd_req                   ),
    .vrd_req                           (vrd_req                   ),
    .brd_req                           (brd_req                   ),
    .bn                                (bn                        ),
    .zqcl_req                          (zqcl_req                  ),
    .zqcs_req                          (1'b0                      ),
    .setid_req                         (1'b0                      ),//TBD
    .selid_req                         (selid_req                 ),
    .cmd_ack                           (cmd_ack                   ),
    .mrr_addr                          (mrr_addr                  ),
    .mrs_addr                          (mrs_addr                  ),
    .pcm_wr_addr                       (pcm_wr_addr               ),
    .pcm_rd_addr                       (pcm_rd_addr               ),
    .mrs_data                          (mrs_data                  ),
    .pcm_wr_data                       (pcm_wr_data               ),
    .pcm_wr_strb                       (8'hff                     ),
    .pcm_wr_data_vld                   (pcm_wr_data_vld           ),
    .wfifo_full                        (wfifo_full                ),
    .wlen                              (wlen                      ),
    .pcm_rfifo_rden                    (pcm_rfifo_rden            ),
    .pcm_rfifo_rdata                   (pcm_rfifo_rdata           ),
    .pcm_rfifo_rvalid                  (pcm_rfifo_rvalid          ),
    .pcm_rfifo_empty                   (pcm_rfifo_empty           ),
    .rlen                              (rlen                      ),
    .ca_trans_done                     (ca_trans_done             ),
    .catm_req                          (catm_req                  ),
    .cstm_req                          (cstm_req                  ),
    .wl_req                            (wltm_req                  ),
    .dqrdtm_req                        (dqrdtm_req                ),
    .dqwrtm_req                        (dqwrtm_req                ),
    .cstm_ack                          (cstm_ack                  ),
    .catm_ack                          (catm_ack                  ),
    .wl_ack                            (wltm_ack                  ),
    .dqrdtm_ack                        (dqrdtm_ack                ),
    .dqwrtm_ack                        (dqwrtm_ack                ),
    .CK_t                              (CK_t                      ),
    .CK_c                              (CK_c                      ),
    .CA                                (CA                        ),
    .CS_n                              (CS_n                      ),
    .DQ                                (DQ                        ),
    .DQS_T                             (DQS_T                     ),
    .DQS_C                             (DQS_C                     ),
    .DBI_DM_n                          (DBI_DM_n                  ) 
    );
 
    pwr_ctrl #(
    `ifdef QUICK_SIM
    .CLK_FREQ                          (SYSCLK_FREQ/100           ) // use in simulation
    `else
    .CLK_FREQ                          (SYSCLK_FREQ               ) // actual value 
    `endif
    )u_pwr_ctrl(
    .clk                               (sys_clk                   ),//100M
    .rst_n                             (sys_rstn                  ),
    .pwr_up_req                        (pwrup_req                 ),
    .pwr_down_req                      (pwrdown_req               ),
    .rst_req                           (1'b0                      ),
        //.vdd_en       	    (VDD_EN          ),
    .vpsh_en                           (VPSH_EN                   ),
    .vph_en                            (VPH_EN                    ),
    .vnh_en                            (VNH_EN                    ),
    .pcm_rst                           (PCM_RESET                 ),
    .cke_pad                           (CKE                       ),
    .pcm_ready                         (pcm_ready                 ) 
    );

    endmodule