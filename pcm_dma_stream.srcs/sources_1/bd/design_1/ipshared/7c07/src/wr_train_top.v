// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-06-04
// version: 1.0
// description: subtop of wr_ctrl and train module
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-06-04  | first version
// --------------------------------------------------------------------------
`timescale 1ns / 1ps
module wr_train_top#(
    parameter       DATA_WIDTH  = 64                ,
    parameter       DQS_WIDTH   = DATA_WIDTH/8      ,
    parameter       STRB_WIDTH  = 4                 ,
    parameter       SYSCLK_FREQ = 100000000           
)(
    //----------- common  interface -----------
    input                       pcm_clk             ,
    input                       pcm_clk_x2          ,
    input                       sys_clk             ,
    input                       dcl_ref_clk         ,
    input                       rst_n               ,
    input                       dcl_rstn            ,
    input                       axi_clk             ,
    input                       axi_rstn            ,
    //----------- wr_ctrl interface -----------
    input                       wfifo_flush         ,
    input                       rfifo_flush         ,
    input                       mrr_req             ,
    input                       mrs_req             ,
    input                       nwr_req             ,
    input                       fwr_en              ,        // force write, combinate with other write req
    input                       vwr_req             ,
    input                       bwr_req             ,
    input                       rfw_req             ,
    input                       nrd_req             ,
    input                       vrd_req             ,
    input                       brd_req             ,
    input   [3:0]               bn                  ,       // burst N; burst length = (N+1)*32B
    input                       zqcl_req            ,
    input                       zqcs_req            ,
    input                       setid_req           ,
    input                       selid_req           ,
    output                      cmd_ack             ,                   

    input   [28:0]              mrr_addr            ,        // 4bit bank, 25bit addr:  BA[3:0] + ADDR[24:0]
    input   [28:0]              mrs_addr            ,
    input   [28:0]              pcm_wr_addr         ,
    input   [28:0]              pcm_rd_addr         ,
    input   [15:0]              mrs_data            ,
    input   [DATA_WIDTH-1:0]    pcm_wr_data         ,
    input   [STRB_WIDTH-1:0]    pcm_wr_strb         ,
    input                       pcm_wr_data_vld     ,
    output                      wfifo_full          ,
    input                       wlen                ,
    input                       pcm_rfifo_rden      ,
    output  [DATA_WIDTH-1:0]    pcm_rfifo_rdata     ,
    output                      pcm_rfifo_rvalid    ,
    output                      pcm_rfifo_empty     ,
    output                      rlen                ,
    //------------ command interface -----------
    output                      ca_trans_done       ,

    //------------ training interface -----------
    input                       catm_req            ,
    input                       cstm_req            ,
    input                       wl_req              ,
    input                       dqrdtm_req          ,
    input                       dqwrtm_req          ,
    output                      cstm_ack            ,
    output                      catm_ack            ,
    output                      wl_ack              ,
    output                      dqrdtm_ack          ,
    output                      dqwrtm_ack          ,
    //------------ PCM interface -----------
    output                      CK_t                ,
    output                      CK_c                ,
    output  [5:0]               CA                  ,
    output                      CS_n                ,
    inout   [7:0]               DQ                  ,
    inout                       DQS_T               ,
    inout                       DQS_C               ,
    inout                       DBI_DM_n
);

    // wr ctrl signals
    wire [DATA_WIDTH-1:0]       dq_rdata                        ;
    wire                        dq_rvalid                       ;
    
    // top_ctrl_reg signals
    wire [8:0]                  RRL,ARL                         ;
    wire [3:0]                  WL                              ;
    wire                        DataFormat                      ;
    wire                        WPream,RPream                   ;
    wire [3:0]                  Rtt_nom,Rtt_wr,Rtt_park         ;
    wire [1:0]                  ODI                             ;
    wire [15:0]                 training_pattern                ;
    wire                        ZQ_CAL_DONE                     ;   
    wire [35:0]                 DEVICE_ID                       ;
    wire                        DDR_SEL                         ;
    
    // train/noraml wr signals mux
    wire                        mrs_req_dqr,mrs_req_wr,mrs_req_mux                          ;
    wire [28:0]                 mrs_addr_dqr,mrs_addr_wr,mrs_addr_mux                       ;
    wire [15:0]                 mrs_data_dqr,mrs_data_wr,mrs_data_mux                       ;
    wire                        vrd_req_dqr,vrd_req_dqw,vrd_req_wr,vrd_req_mux              ;
    
    wire                        vwr_req_dqw,vwr_req_wr,vwr_req_mux                          ;
    wire [28:0]                 pcm_wr_addr_dqw,pcm_wr_addr_wr,pcm_wr_addr_mux              ;
    wire [DATA_WIDTH-1:0]       pcm_wr_data_dqw,pcm_wr_data_wr,pcm_wr_data_mux              ;
    wire                        pcm_wr_data_vld_dqw,pcm_wr_data_vld_wr,pcm_wr_data_vld_mux  ;
    
    // CA/CSn parallel input
    wire [71:0]                 CA_parallel_wr,CA_parallel_train;
    wire [11:0]                 CSn_parallel_wr, CSn_parallel_train;
    wire                        trans_req_wr,trans_req_train    ;
    wire [23:0]                 CA_OSERDESE_in                  ;
    wire [3:0]                  CSn_OSERDESE_in                 ;
    // cmd_trans
    wire                        trans_valid                     ;
    
    // DQ/DQS parallel input mux
    wire [DATA_WIDTH-1:0]       dq_wdata_wr,dq_wdata_train      ;
    wire                        dq_wvalid_wr,dq_wvalid_train    ;
    wire [DQS_WIDTH-1:0]        dqs_wdata_wr,dqs_wdata_train    ;
    wire [DQS_WIDTH-1:0]        dqs_wvalid_wr,dqs_wvalid_train  ;
    wire [DATA_WIDTH-1:0]       dq_wdata                        ;
    wire [STRB_WIDTH-1:0]        dm_wdata                       ;
    wire                        dq_wdata_oe                     ;
    wire [DQS_WIDTH-1:0]        dqs_wdata                       ;
    wire [DQS_WIDTH-1:0]        dqs_wdata_oe                    ;

    wire                        trans_mux                       ; 

    
    // connect with FPGA phy
    wire                        ld_odelay_ca,ld_odelay_cs       ;
    wire                        ld_odelay_dq,ld_odelay_dqs      ;
    wire                        ld_idelay_dq,ld_idelay_dqs      ;
    wire [8:0]                  cnt_delay                       ;
    wire [8:0]                  cnt_odelay_dq                   ;
    wire [8:0]                  cnt_idelay_dq,cnt_idelay_dqs    ;
    wire [DATA_WIDTH-1:0]       rd_dq_phy                       ;
    wire [DQS_WIDTH-1:0]        rd_dqs_phy                      ;
    
    // wr_train_req_edge
    wire                        mrr_req_edge                    ;
    wire                        mrs_req_edge                    ;
    wire                        nwr_req_edge                    ;
    wire                        fwr_req_edge                    ;
    wire                        vwr_req_edge                    ;
    wire                        bwr_req_edge                    ;
    wire                        rfw_req_edge                    ;
    wire                        nrd_req_edge                    ;
    wire                        vrd_req_edge                    ;
    wire                        brd_req_edge                    ;
    wire                        cstm_req_edge                   ;
    wire                        catm_req_edge                   ;
    wire                        wl_req_edge                     ;
    
    // signal assignment
    assign mrs_req_wr           = mrs_req;
    assign mrs_addr_wr          = mrs_addr;
    assign mrs_data_wr          = mrs_data;
    assign vrd_req_wr           = vrd_req;
    assign vwr_req_wr           = vwr_req;
    assign pcm_wr_addr_wr       = pcm_wr_addr;
    assign pcm_wr_data_wr       = pcm_wr_data;
    assign pcm_wr_data_vld_wr   = pcm_wr_data_vld;


wr_train_req_edge u_wr_train_req_edge(
    .sys_clk       	        (sys_clk                ),   
    .rst_n        	        (rst_n                  ),
    .mrr_req      	        (mrr_req                ),
    .mrs_req      	        (mrs_req_mux            ),
    .nwr_req      	        (nwr_req                ),
    .vwr_req                (vwr_req_mux            ),
    .bwr_req                (bwr_req                ),
    .rfw_req                (rfw_req                ),
    .nrd_req      	        (nrd_req                ),
    .vrd_req      	        (vrd_req_mux            ),
    .brd_req      	        (brd_req                ),
    .zqcl_req     	        (zqcl_req               ),
    .zqcs_req     	        (zqcs_req               ),
    .setid_req    	        (setid_req              ),
    .selid_req    	        (selid_req              ),
    .cstm_req     	        (cstm_req               ),
    .catm_req     	        (catm_req               ),
    .wl_req       	        (wl_req                 ),
    .mrr_req_edge  	        (mrr_req_edge           ),
    .mrs_req_edge  	        (mrs_req_edge           ),
    .nwr_req_edge  	        (nwr_req_edge           ),
    .fwr_req_edge  	        (fwr_req_edge           ),
    .vwr_req_edge  	        (vwr_req_edge           ),
    .bwr_req_edge  	        (bwr_req_edge           ),
    .rfw_req_edge  	        (rfw_req_edge           ),
    .nrd_req_edge  	        (nrd_req_edge           ),
    .vrd_req_edge  	        (vrd_req_edge           ),
    .brd_req_edge  	        (brd_req_edge           ),
    .zqcl_req_edge          (zqcl_req_edge          ),
    .zqcs_req_edge          (zqcs_req_edge          ),
    .setid_req_edge         (setid_req_edge         ),
    .selid_req_edge         (selid_req_edge         ),
    .cstm_req_edge          (cstm_req_edge          ),
    .catm_req_edge          (catm_req_edge          ),
    .wl_req_edge            (wl_req_edge            )
);

top_ctrl_reg u_top_ctrl_reg(
    .clk          	        (sys_clk                ),
    .rst_n        	        (rst_n                  ),
    .mrr_req      	        (mrr_req_edge           ),
    .mrs_req      	        (mrs_req_edge           ),
    .mrr_addr               (mrr_addr               ),
    .mrs_addr               (mrs_addr_mux           ),
    .wdata        	        (mrs_data_mux           ),
    .rdata        	        (pcm_rfifo_rdata        ),
    .rvalid       	        (pcm_rfifo_rvalid       ),
    .RRL          	        (RRL                    ),
    .Rtt_nom        	    (Rtt_nom                ),
    .ODI                	(ODI                    ),
    .ARL          	        (ARL                    ),
    .Rtt_wr        	        (Rtt_wr                 ),
    .WL          	        (WL                     ),
    .DataFormat 	        (DataFormat             ),
    .WPream       	        (WPream                 ),
    .RPream       	        (RPream                 ),
    .Rtt_park               (Rtt_park               ),
    .training_pattern       (training_pattern       ),
    .ZQ_CAL_DONE          	(ZQ_CAL_DONE            ),
    .DEVICE_ID          	(DEVICE_ID              ),
    .DDR_SEL          	    (DDR_SEL                )
);

wr_ctrl #(
    .DATA_WIDTH      	    (DATA_WIDTH             ),
    .DQS_WIDTH              (DQS_WIDTH              ),
    .STRB_WIDTH             (STRB_WIDTH             )     
)u_wr_ctrl( 
    .clk             	    (sys_clk                ),
    .rst_n           	    (rst_n                  ),
    .axi_clk                (axi_clk                ),
    .axi_rstn               (axi_rstn               ),
    .RRL             	    (RRL                    ),
    .WL                     (WL                     ),
    .ARL             	    (ARL                    ),
    .data_format     	    (DataFormat             ),
    .WPream           	    (WPream                 ),
    .RPream            	    (RPream                 ),
    .wfifo_flush            (wfifo_flush            ),
    .rfifo_flush            (rfifo_flush            ),
    .mrr_req         	    (mrr_req_edge           ),
    .mrs_req         	    (mrs_req_edge           ),
    .cmd_ack         	    (cmd_ack                ),
    .nwr_req         	    (nwr_req_edge           ),
    .fwr_en         	    (fwr_en                 ),
    .vwr_req         	    (vwr_req_edge           ),
    .bwr_req         	    (bwr_req_edge           ),
    .rfw_req          	    (rfw_req_edge           ),
    .nrd_req         	    (nrd_req_edge           ),
    .vrd_req         	    (vrd_req_edge           ),
    .brd_req         	    (brd_req_edge           ),
    .bn               	    (bn                     ),   
    .zqcl_req          	    (zqcl_req_edge          ),
    .zqcs_req               (zqcs_req_edge          ),
    .setid_req              (setid_req_edge         ),
    .selid_req              (selid_req_edge         ),
    .mrr_addr               (mrr_addr               ),
    .mrs_addr               (mrs_addr_mux           ),
    .mrs_data               (mrs_data_mux           ),
    .pcm_wr_addr            (pcm_wr_addr_mux        ),
    .pcm_rd_addr            (pcm_rd_addr            ),
    .pcm_wr_data            (pcm_wr_data_mux        ),
    .pcm_wr_strb            (pcm_wr_strb            ), // TBD
    .pcm_wr_data_vld        (pcm_wr_data_vld_mux    ),
    .wfifo_full             (wfifo_full             ),
    .wlen            	    (wlen                   ),
    .rfifo_rden             (pcm_rfifo_rden         ),
    .rfifo_rdata            (pcm_rfifo_rdata        ),
    .rfifo_rvalid           (pcm_rfifo_rvalid       ),
    .rfifo_empty            (pcm_rfifo_empty        ),
    .rlen            	    (rlen                   ),
    .trans_start            (trans_start            ),
    .trans_valid            (trans_valid            ),
    .trans_done     	    (ca_trans_done          ),
    .CA_parallel       	    (CA_parallel_wr         ),
    .CSn_parallel           (CSn_parallel_wr        ),
    .trans_req       	    (trans_req_wr           ),
    .dq_wdata         	    (dq_wdata_wr            ),
    .dm_wdata         	    (dm_wdata               ), // only wr mode use DM_n
    .dq_wvalid         	    (dq_wvalid_wr           ),
    .dqs_wdata       	    (dqs_wdata_wr           ),
    .dqs_wvalid       	    (dqs_wvalid_wr          ),
    .dq_rdata          	    (dq_rdata               ),
    .dq_rvalid              (dq_rvalid              )
);

cmd_trans u_cmd_trans(
    .clk         	        (sys_clk                ),
    .rst_n       	        (rst_n                  ),
    .trans_mux              (trans_mux              ),
    .CA_parallel_train      (CA_parallel_train      ),
    .CA_parallel_wr         (CA_parallel_wr         ),
    .CSn_parallel_train     (CSn_parallel_train     ),
    .CSn_parallel_wr        (CSn_parallel_wr        ),
    .CA_OSERDESE_in         (CA_OSERDESE_in         ),
    .CSn_OSERDESE_in        (CSn_OSERDESE_in        ),
    .trans_req_train  	    (trans_req_train        ),
    .trans_req_wr   	    (trans_req_wr           ),
    .trans_start 	        (trans_start            ),
    .trans_valid  	        (trans_valid            ), 
    .trans_done  	        (ca_trans_done          )
);

// data_proc instance
data_proc #(
    .DATA_WIDTH             (DATA_WIDTH             ),
    .DQS_WIDTH              (DQS_WIDTH              )
)u_data_proc(       
    .clk                    (sys_clk                ),
    .rst_n     	            (rst_n                  ),
    .WPream     	        (WPream                 ),
    .RPream     	        (RPream                 ),
    .trans_mux              (trans_mux              ),
    .dq_wdata_train         (dq_wdata_train         ),
    .dq_wdata_wr            (dq_wdata_wr            ),
    .dq_wvalid_train        (dq_wvalid_train        ),
    .dq_wvalid_wr           (dq_wvalid_wr           ),
    .dqs_wdata_train        (dqs_wdata_train        ),
    .dqs_wdata_wr           (dqs_wdata_wr           ),
    .dqs_wvalid_train       (dqs_wvalid_train       ),
    .dqs_wvalid_wr          (dqs_wvalid_wr          ),
    .dq_wdata               (dq_wdata               ),
    .dq_wdata_oe            (dq_wdata_oe            ),
    .dqs_wdata              (dqs_wdata              ),
    .dqs_wdata_oe           (dqs_wdata_oe           ),
    .rd_dq_phy              (rd_dq_phy              ),
    .rd_dqs_phy             (rd_dqs_phy             ),
    .dq_rdata               (dq_rdata               ),
    .dq_rvalid              (dq_rvalid              )
);      

training #(
    .DATA_WIDTH             (DATA_WIDTH             ),
    .DQS_WIDTH              (DQS_WIDTH              ),
    .CK_FREQ                (SYSCLK_FREQ            ) 
)u_training(            
    .clk             	    (sys_clk                ),
    .rst_n           	    (rst_n                  ),
    .cstm_req        	    (cstm_req_edge          ),
    .catm_req        	    (catm_req_edge          ),
    .wl_req         	    (wl_req_edge            ),
    .cstm_ack        	    (cstm_ack               ),
    .catm_ack        	    (catm_ack               ),
    .wl_ack          	    (wl_ack                 ),
    .trans_start       	    (trans_start            ),
    .trans_valid     	    (trans_valid            ),
    .trans_done  	        (ca_trans_done          ),
    .CA_parallel     	    (CA_parallel_train      ),
    .CSn_parallel    	    (CSn_parallel_train     ),
    .trans_req  	        (trans_req_train        ),
    .dq_wdata        	    (dq_wdata_train         ),
    .dq_wvalid        	    (dq_wvalid_train        ),
    .dqs_wdata        	    (dqs_wdata_train        ),
    .dqs_wvalid        	    (dqs_wvalid_train       ),
    .dq_rdata        	    (rd_dq_phy              ), 
    .dq_rvalid       	    (1'b1                   ),   //TBD
    .cnt_delay         	    (cnt_delay              ),
    .ld_odelay_ca           (ld_odelay_ca           ),
    .ld_odelay_cs           (ld_odelay_cs           ),
    .ld_odelay_dqs          (ld_odelay_dqs          ),
    .envtc_odelay_ca        (envtc_odelay_ca        ),
    .envtc_odelay_cs        (envtc_odelay_cs        ),
    .envtc_odelay_dqs       (envtc_odelay_dqs       )
);

dq_read_train u_dq_read_train(
    .clk                  	(sys_clk                ),
    .reset_n              	(rst_n                  ),
    .dqrdtm_req           	(dqrdtm_req             ),
    .dqrdtm_ack           	(dqrdtm_ack             ),
    .trans_done           	(ca_trans_done          ),
    .mrs_req              	(mrs_req_dqr            ),
    .mrs_addr             	(mrs_addr_dqr           ),
    .mrs_data             	(mrs_data_dqr           ),
    .vrd_req              	(vrd_req_dqr            ),
    .pcm_rd_data          	(rdata                  ),  //TBD
    .pcm_rd_data_vld      	(rvalid                 ),
    .en_vtc_idelay_dq       (envtc_idelay_dq        ),
    .cntvaluein_idelay_dq 	(cnt_idelay_dq          ),
    .ld_idelay_dq         	(ld_idelay_dq           )
);

dq_write_train u_dq_write_train(
    .clk                  	(sys_clk                ),
    .reset_n              	(rst_n                  ),
    .dqwrtm_req           	(dqwrtm_req             ),
    .dqwrtm_ack           	(dqwrtm_ack             ),
    .vwr_req              	(vwr_req_dqw            ),
    .pcm_wr_addr          	(pcm_wr_addr_dqw        ),
    .pcm_wr_data          	(pcm_wr_data_dqw        ),
    .pcm_wr_data_vld      	(pcm_wr_data_vld_dqw    ),
    .vrd_req              	(vrd_req_dqw            ),
    .pcm_rd_data          	(rdata                  ),  //TBD
    .pcm_rd_data_vld      	(rvalid                 ),
    .trans_done           	(ca_trans_done          ),
    .cmd_ack              	(cmd_ack                ),
    .en_vtc_odelay_dq       (envtc_odelay_dq        ),
    .cntvaluein_odelay_dq 	(cnt_odelay_dq          ),
    .ld_odelay_dq         	(ld_odelay_dq           )
);

trans_mux #(
    .DATA_WIDTH             (DATA_WIDTH         )
)u_trans_mux(
    .clk                    (sys_clk            ),
    .rst_n                  (rst_n              ),
    .cstm_req               (cstm_req_edge      ),
    .catm_req               (catm_req_edge      ),
    .wl_req                 (wl_req_edge        ),
    .dqrdtm_req             (dqrdtm_req         ),
    .dqwrtm_req             (dqwrtm_req         ),
    .cstm_ack               (cstm_ack           ),
    .catm_ack               (catm_ack           ),
    .wl_ack                 (wl_ack             ),
    .dqrdtm_ack             (dqrdtm_ack         ),
    .dqwrtm_ack             (dqwrtm_ack         ),
    .mrs_req_dqr            (mrs_req_dqr        ),
    .mrs_req_wr             (mrs_req_wr         ),
    .mrs_addr_dqr           (mrs_addr_dqr       ),
    .mrs_addr_wr            (mrs_addr_wr        ),
    .mrs_data_dqr           (mrs_data_dqr       ),
    .mrs_data_wr            (mrs_data_wr        ),
    .vrd_req_dqr            (vrd_req_dqr        ),
    .vrd_req_dqw            (vrd_req_dqw        ),
    .vrd_req_wr             (vrd_req_wr         ),
    .mrs_req_mux            (mrs_req_mux        ),
    .mrs_addr_mux           (mrs_addr_mux       ),
    .mrs_data_mux           (mrs_data_mux       ),
    .vrd_req_mux            (vrd_req_mux        ),
    .vwr_req_dqw            (vwr_req_dqw        ),
    .vwr_req_wr             (vwr_req_wr         ),
    .pcm_wr_addr_dqw        (pcm_wr_addr_dqw    ),
    .pcm_wr_addr_wr         (pcm_wr_addr_wr     ),
    .pcm_wr_data_dqw        (pcm_wr_data_dqw    ),
    .pcm_wr_data_wr         (pcm_wr_data_wr     ),
    .pcm_wr_data_vld_dqw    (pcm_wr_data_vld_dqw),
    .pcm_wr_data_vld_wr     (pcm_wr_data_vld_wr ),
    .vwr_req_mux            (vwr_req_mux        ),
    .pcm_wr_addr_mux        (pcm_wr_addr_mux    ),
    .pcm_wr_data_mux        (pcm_wr_data_mux    ),
    .pcm_wr_data_vld_mux    (pcm_wr_data_vld_mux),
    .trans_mux              (trans_mux          )
);

phy_8_1 #(
    .SYSCLK_FREQ            (SYSCLK_FREQ            ),
    .DATA_WIDTH      	    (DATA_WIDTH             ),
    .DQS_WIDTH              (DQS_WIDTH              ),
    .STRB_WIDTH             (STRB_WIDTH             )    
)u_pcm_phy(
    .clk                    (pcm_clk                ),
    .clk2                   (pcm_clk_x2             ),
    .clk4                   (pcm_clk_x4             ),
    .clkdiv                 (sys_clk                ),
    .ref_clk                (dcl_ref_clk            ),
    .rst_n                  (rst_n                  ),
    .dcl_rstn               (dcl_rstn               ),
    .ck_sel                 (1'b1                   ),
    .CA_OSERDESE_in         (CA_OSERDESE_in         ),
    .CSn_OSERDESE_in        (CSn_OSERDESE_in        ),
    .dq_wdata               (dq_wdata               ),
    .dm_wdata               (dm_wdata               ),
    .dqs_wdata              (dqs_wdata              ),
    .dq_phy_rdata           (rd_dq_phy              ),
    .dqs_phy_rdata          (rd_dqs_phy             ),
    .dq_valid               (dq_wdata_oe            ),
    .dqs_valid              (dqs_wdata_oe           ),
    .ld_odelay_ca           (ld_odelay_ca           ),
    .ld_odelay_cs           (ld_odelay_cs           ),
    .ld_odelay_dq           (ld_odelay_dq           ),
    .ld_odelay_dqs          (ld_odelay_dqs          ),
    .ld_idelay_dq           (ld_idelay_dq           ),
    .ld_idelay_dqs          (ld_idelay_dqs          ),
    .cnt_odelay_ca          (cnt_delay              ),
    .cnt_odelay_cs          (cnt_delay              ),
    .cnt_odelay_dq          (cnt_odelay_dq          ),
    .cnt_odelay_dqs         (cnt_delay              ),
    .cnt_idelay_dq          (cnt_idelay_dq          ), 
    .cnt_idelay_dqs         (cnt_idelay_dqs         ),
    .envtc_odelay_ca        (envtc_odelay_ca        ),
    .envtc_odelay_cs        (envtc_odelay_cs        ),
    .envtc_odelay_dq        (envtc_odelay_dq        ),
    .envtc_odelay_dqs       (envtc_odelay_dqs       ),
    .envtc_idelay_dq        (envtc_idelay_dq        ),
    .envtc_idelay_dqs       (1'b1       ), //TBD
    .CK_t                   (CK_t                   ),
    .CK_c                   (CK_c                   ),
    .CA                     (CA                     ),
    .CS_n                   (CS_n                   ),
    .DQ                     (DQ                     ),
    .DQS_T                  (DQS_T                  ),
    .DQS_C                  (DQS_C                  ),
    .DBI_DM_n               (DBI_DM_n               )
);


endmodule


// trans mux: use generate signal to select  xx_wr and xx_train
module trans_mux#(
    parameter   DATA_WIDTH  = 64
)(
    input                           clk                 ,
    input                           rst_n               ,
    input                           cstm_req            , // need posedge input , only 1T high time
    input                           catm_req            ,
    input                           wl_req              ,
    input                           dqrdtm_req          ,
    input                           dqwrtm_req          ,
    input                           cstm_ack            ,
    input                           catm_ack            ,
    input                           wl_ack              ,
    input                           dqrdtm_ack          ,
    input                           dqwrtm_ack          ,

    input                           mrs_req_dqr         ,
    input                           mrs_req_wr          ,
    input       [28:0]              mrs_addr_dqr        ,
    input       [28:0]              mrs_addr_wr         ,
    input       [15:0]              mrs_data_dqr        ,
    input       [15:0]              mrs_data_wr         ,
    input                           vrd_req_dqr         ,
    input                           vrd_req_dqw         ,
    input                           vrd_req_wr          ,

    output                          mrs_req_mux         ,
    output      [28:0]              mrs_addr_mux        ,
    output      [15:0]              mrs_data_mux        ,

    input                           vwr_req_dqw         ,
    input                           vwr_req_wr          ,
    input       [28:0]              pcm_wr_addr_dqw     ,
    input       [28:0]              pcm_wr_addr_wr      ,
    input       [DATA_WIDTH-1:0]    pcm_wr_data_dqw     ,
    input       [DATA_WIDTH-1:0]    pcm_wr_data_wr      ,
    input                           pcm_wr_data_vld_dqw ,
    input                           pcm_wr_data_vld_wr  ,
    
    output                          vwr_req_mux         ,
    output      [28:0]              pcm_wr_addr_mux     ,
    output      [DATA_WIDTH-1:0]    pcm_wr_data_mux     ,
    output                          pcm_wr_data_vld_mux ,
    output                          vrd_req_mux         ,
    output reg                      trans_mux             // output to cmd_trans/data_proc 0: select noraml wr; 1: select train   
);

    wire     dqr_valid,dqw_valid;

always @(posedge clk or negedge rst_n) begin
    if(~rst_n)
        trans_mux <= 1'b0;
    else if(cstm_req || catm_req || wl_req)
        trans_mux <= 1'b1;
    else if(cstm_ack || catm_ack || wl_ack)
        trans_mux <= 1'b0;
end

dff_latch #(1) u_dqr_valid ( .clk(clk), .rst_n(rst_n), .set(dqrdtm_req), .clr(dqrdtm_ack), .din(1'b1), .dout(dqr_valid) );
dff_latch #(1) u_dqw_valid ( .clk(clk), .rst_n(rst_n), .set(dqwrtm_req), .clr(dqwrtm_ack), .din(1'b1), .dout(dqw_valid) );

assign mrs_req_mux  = dqr_valid ? mrs_req_dqr  : mrs_req_wr ;
assign mrs_addr_mux = dqr_valid ? mrs_addr_dqr : mrs_addr_wr;
assign mrs_data_mux = dqr_valid ? mrs_data_dqr : mrs_data_wr;

assign vrd_req_mux  = dqr_valid ? vrd_req_dqr  :
                      dqw_valid ? vrd_req_dqw  : vrd_req_wr ;

assign vwr_req_mux          = dqw_valid ? vwr_req_dqw           : vwr_req_wr        ;
assign pcm_wr_addr_mux      = dqw_valid ? pcm_wr_addr_dqw       : pcm_wr_addr_wr    ;
assign pcm_wr_data_mux      = dqw_valid ? pcm_wr_data_dqw       : pcm_wr_data_wr    ;
assign pcm_wr_data_vld_mux  = dqw_valid ? pcm_wr_data_vld_dqw   : pcm_wr_data_vld_wr;

endmodule

module wr_train_req_edge(
    input sys_clk,
    input rst_n,
    input mrr_req,
    input mrs_req,
    input nwr_req,
    input vwr_req,
    input bwr_req,
    input rfw_req,
    input nrd_req,
    input vrd_req,
    input brd_req,
    input zqcl_req,
    input zqcs_req,
    input setid_req,
    input selid_req,
    input cstm_req,
    input catm_req,
    input wl_req,
    output mrr_req_edge,
    output mrs_req_edge,
    output nwr_req_edge,
    output fwr_req_edge,
    output vwr_req_edge,
    output bwr_req_edge,
    output rfw_req_edge,
    output nrd_req_edge,
    output vrd_req_edge,
    output brd_req_edge,
    output zqcl_req_edge,
    output zqcs_req_edge,
    output setid_req_edge,
    output selid_req_edge,
    output cstm_req_edge,
    output catm_req_edge,
    output wl_req_edge
);

    edge_detect u_mrr_req_edge   ( .clk(sys_clk), .rst_n(rst_n), .din(mrr_req     ), .pos_edge(mrr_req_edge  ), .neg_edge()  );
    edge_detect u_mrs_req_edge   ( .clk(sys_clk), .rst_n(rst_n), .din(mrs_req     ), .pos_edge(mrs_req_edge  ), .neg_edge()  );
    edge_detect u_nwr_req_edge   ( .clk(sys_clk), .rst_n(rst_n), .din(nwr_req     ), .pos_edge(nwr_req_edge  ), .neg_edge()  );
    edge_detect u_vwr_req_edge   ( .clk(sys_clk), .rst_n(rst_n), .din(vwr_req     ), .pos_edge(vwr_req_edge  ), .neg_edge()  );
    edge_detect u_bwr_req_edge   ( .clk(sys_clk), .rst_n(rst_n), .din(bwr_req     ), .pos_edge(bwr_req_edge  ), .neg_edge()  );
    edge_detect u_rfw_req_edge   ( .clk(sys_clk), .rst_n(rst_n), .din(rfw_req     ), .pos_edge(rfw_req_edge  ), .neg_edge()  );
    edge_detect u_nrd_req_edge   ( .clk(sys_clk), .rst_n(rst_n), .din(nrd_req     ), .pos_edge(nrd_req_edge  ), .neg_edge()  );
    edge_detect u_vrd_req_edge   ( .clk(sys_clk), .rst_n(rst_n), .din(vrd_req     ), .pos_edge(vrd_req_edge  ), .neg_edge()  );
    edge_detect u_brd_req_edge   ( .clk(sys_clk), .rst_n(rst_n), .din(brd_req     ), .pos_edge(brd_req_edge  ), .neg_edge()  );
    edge_detect u_zqcl_req_edge  ( .clk(sys_clk), .rst_n(rst_n), .din(zqcl_req    ), .pos_edge(zqcl_req_edge ), .neg_edge()  );
    edge_detect u_zqcs_req_edge  ( .clk(sys_clk), .rst_n(rst_n), .din(zqcs_req    ), .pos_edge(zqcs_req_edge ), .neg_edge()  );
    edge_detect u_setid_req_edge ( .clk(sys_clk), .rst_n(rst_n), .din(setid_req   ), .pos_edge(setid_req_edge), .neg_edge()  );
    edge_detect u_selid_req_edge ( .clk(sys_clk), .rst_n(rst_n), .din(selid_req   ), .pos_edge(selid_req_edge), .neg_edge()  );
    edge_detect u_cstm_req_edge  ( .clk(sys_clk), .rst_n(rst_n), .din(cstm_req    ), .pos_edge(cstm_req_edge ), .neg_edge()  );
    edge_detect u_catm_req_edge  ( .clk(sys_clk), .rst_n(rst_n), .din(catm_req    ), .pos_edge(catm_req_edge ), .neg_edge()  );
    edge_detect u_wl_req_edge    ( .clk(sys_clk), .rst_n(rst_n), .din(wl_req      ), .pos_edge(wl_req_edge   ), .neg_edge()  );


endmodule