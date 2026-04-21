// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-06-13
// version: 1.0
// description: test 8:1 serdeses
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-06-13  | first version   
// --------------------------------------------------------------------------
module phy_8_1 #(
    parameter                           SYSCLK_FREQ = 25000000     ,
    parameter                           REFCLK_FREQ = 300          ,
    parameter                           DATA_WIDTH  = 64           ,
    parameter                           DQS_WIDTH   = DATA_WIDTH/8 ,
    parameter                           STRB_WIDTH  = 4         
)(
    input                               clk                        ,
    input                               clk2                       ,
    input                               clk4                       ,
    input                               clkdiv                     ,
    input                               ref_clk                    ,
    input                               rst_n                      ,
    input                               dcl_rstn                   ,
    input                               ck_sel                     ,
    
    input              [  23:0]         CA_OSERDESE_in             ,
    input              [   3:0]         CSn_OSERDESE_in            ,
    input              [  63:0]         dq_wdata                   ,
    input   [STRB_WIDTH-1:0]            dm_wdata                   ,
    input              [   7:0]         dqs_wdata                  ,
    output             [  63:0]         dq_phy_rdata               ,
    output             [   7:0]         dqs_phy_rdata              ,
    input                               dq_valid                   ,
    input              [   7:0]         dqs_valid                  ,
    input                               ld_odelay_ca               ,
    input                               ld_odelay_cs               ,
    input                               ld_odelay_dq               ,
    input                               ld_odelay_dqs              ,
    input                               ld_idelay_dq               ,
    input                               ld_idelay_dqs              ,
    input              [   8:0]         cnt_odelay_ca              ,
    input              [   8:0]         cnt_odelay_cs              ,
    input              [   8:0]         cnt_odelay_dq              ,
    input              [   8:0]         cnt_odelay_dqs             ,
    input              [   8:0]         cnt_idelay_dq              ,
    input              [   8:0]         cnt_idelay_dqs             ,
    input                               envtc_odelay_ca            ,
    input                               envtc_odelay_cs            ,
    input                               envtc_odelay_dq            ,
    input                               envtc_odelay_dqs           ,
    input                               envtc_idelay_dq            ,
    input                               envtc_idelay_dqs           ,
    output                              CK_t                       ,
    output                              CK_c                       ,
    output             [   5:0]         CA                         ,
    output                              CS_n                       ,
    inout              [   7:0]         DQ                         ,
    inout                               DQS_T                      ,
    inout                               DQS_C                      ,
    inout                               DBI_DM_n               

    );

    // (T/16)/0.004
    localparam DELAY_VALUE = 
        (SYSCLK_FREQ == 100_000_000 ) ? 156 :
        (SYSCLK_FREQ ==  93_750_000 ) ? 167 :
        (SYSCLK_FREQ ==  87_500_000 ) ? 178 :
        (SYSCLK_FREQ ==  81_250_000 ) ? 192 :
        (SYSCLK_FREQ ==  75_000_000 ) ? 208 :
        (SYSCLK_FREQ ==  68_750_000 ) ? 227 :
        (SYSCLK_FREQ ==  62_500_000 ) ? 250 :
        (SYSCLK_FREQ ==  60_000_000 ) ? 260 :
        (SYSCLK_FREQ ==  56_250_000 ) ? 278 :
        (SYSCLK_FREQ ==  52_500_000 ) ? 298 : 
        (SYSCLK_FREQ ==  50_000_000 ) ? 312 : 
        (SYSCLK_FREQ ==  48_750_000 ) ? 320 : 
        (SYSCLK_FREQ ==  45_000_000 ) ? 347 :
        (SYSCLK_FREQ ==  43_750_000 ) ? 357 : 
        (SYSCLK_FREQ ==  41_250_000 ) ? 380 : 
        (SYSCLK_FREQ ==  37_500_000 ) ? 420 :
        (SYSCLK_FREQ ==  35_325_000 ) ? 439 :
        (SYSCLK_FREQ ==  33_750_000 ) ? 464 :
        (SYSCLK_FREQ ==  31_250_000 ) ? 500 : 
        (SYSCLK_FREQ ==  30_000_000 ) ? 511 : 511;

    wire [7:0]          dq_oserdese     ;
    wire [7:0]          dq_odelay       ;
    wire [7:0]          dq_ibuf         ;
    wire [7:0]          dq_idelay       ;
    wire [7:0]          dq_oe           ;

    wire                dm_oserdese     ;
    wire                dm_odelay       ;
    wire                dm_ibuf         ;
    wire                dm_idelay       ;

    wire                dqs_oserdese    ;
    wire                dqs_odelay      ;
    wire                dqs_ibuf        ;
    wire                dqs_idelay      ;
    wire                dqs_oe          ;

    wire [5:0]          ca_oserdese     ;
    wire [5:0]          ca_odelay       ;
    wire                cs_oserdese     ;
    wire                cs_odelay       ;
    
    wire [7:0] clk_data;
    assign clk_data = ck_sel ? 8'haa : 8'haa;

    oserdese3_inst #(
        .INIT           (1'b1               )
    )u_ck_oserdese(
        .CLK            (clk                ),
        .CLKDIV         (clkdiv             ),
        .RST            (~rst_n             ),
        .D7             (clk_data[7]  ),
        .D6             (clk_data[6]  ),
        .D5             (clk_data[5]  ),
        .D4             (clk_data[4]  ),
        .D3             (clk_data[3]  ),
        .D2             (clk_data[2]  ),
        .D1             (clk_data[1]  ),
        .D0             (clk_data[0]  ),
        .T              (1'b1          ),
        .OQ             (clk_oserdese    )
    );

    odelay3_inst #(
        .DELAY_FORMAT   ("TIME"         ),
        .DELAY_TYPE     ("FIXED"         ),
        .DELAY_VALUE    (DELAY_VALUE     ),
        .REFCLK_FREQ    (REFCLK_FREQ     )
    )u_CK_odelay(
        .CLK            (clkdiv             ),
        .RST            (~rst_n             ),
        .CNTVALUEIN     (9'h0      ),
        .EN_VTC         (1'b1    ),
        .LOAD           (1'b0       ),
        .ODATAIN        (clk_oserdese     ),
        .DATAOUT        (clk_delay       )
    );

    OBUFDS u_ck_gen ( .O(CK_t),   .OB(CK_c),    .I(clk_delay) );


    // TBD
    reg dqs_oe_pre;
    wire[7:0] dqs_valid_latch0,dqs_valid_latch1;
    dff_pipe #( .DWIDTH(8)) u_dqs_valid_latch0 ( .clk(clkdiv), .rst_n(rst_n), .en(1'b1), .din(dqs_valid        ), .dout(dqs_valid_latch0) );
    dff_pipe #( .DWIDTH(8)) u_dqs_valid_latch1 ( .clk(clkdiv), .rst_n(rst_n), .en(1'b1), .din(dqs_valid_latch0 ), .dout(dqs_valid_latch1) );

    reg [1:0] cnt;
    always@(posedge clk or negedge rst_n) begin
        if(~rst_n)
            cnt <= 2'h0;
        else if((dqs_valid_latch0 == 8'hff) && (dqs_valid_latch1 == 8'hff) )
            cnt <= 2'h0;
        else
            cnt <= cnt + 1'b1;
    end

    always @(posedge clk or negedge rst_n) begin //200M
        if(~rst_n)
            dqs_oe_pre <= 1'b1;
        else begin
            case(cnt)
                2'd0: dqs_oe_pre <= dqs_valid_latch1[2];
                2'd1: dqs_oe_pre <= dqs_valid_latch1[4];
                2'd2: dqs_oe_pre <= dqs_valid_latch0[6];
                2'd3: dqs_oe_pre <= dqs_valid_latch0[0];
            endcase
        end
    end

    //--------------------------- DQ  ---------------------------
    wire [63:0] dq_wdata_latch;
    wire [63:0] dq_wdata_new;
    dff_pipe #( .DWIDTH(64)) u_dq_wdata_latch ( .clk(clkdiv), .rst_n(rst_n), .en(1'b1), .din(dq_wdata      ), .dout(dq_wdata_latch) );
    assign dq_wdata_new = {dq_wdata_latch[7:0],dq_wdata[63:8]};

    genvar i;
    generate 
        for(i = 0;i < 8;i = i + 1)begin: dq_block

            oserdese3_inst u_dq0_oserdese(
                .CLK            (clk                ),
                .CLKDIV         (clkdiv             ),
                .RST            (~rst_n             ),
                .D7             (dq_wdata_new[i + 8*0]  ),
                .D6             (dq_wdata_new[i + 8*1]  ),
                .D5             (dq_wdata_new[i + 8*2]  ),
                .D4             (dq_wdata_new[i + 8*3]  ),
                .D3             (dq_wdata_new[i + 8*4]  ),
                .D2             (dq_wdata_new[i + 8*5]  ),
                .D1             (dq_wdata_new[i + 8*6]  ),
                .D0             (dq_wdata_new[i + 8*7]  ),
                .T              (dqs_oe_pre         ),
                .OQ             (dq_oserdese[i]     ),
                .T_OUT          (dq_oe[i]           )
            );

            odelay3_inst #(
               .DELAY_TYPE     ("FIXED"         ),
               .DELAY_VALUE    (DELAY_VALUE     ),
               .REFCLK_FREQ    (REFCLK_FREQ     )
            )u_dq_odelay(
               .CLK            (clkdiv             ),
               .RST            (~rst_n             ),
               .CNTVALUEIN     (9'h0    ),
               .EN_VTC         (1'b1    ),
               .LOAD           (1'b0    ),
               .ODATAIN        (dq_oserdese[i]        ),
               .DATAOUT        (dq_odelay[i]          )
            );
            

            //! iobuf_dcien_inst u_dq_iobuf(
            //!     .DCITERMDISABLE (1'b0               ),
            //!     .IBUFDISABLE    (1'b0               ),
            //!     .I              (dq_odelay[i]       ),
            //!     .T              (dq_oe[i]           ),
            //!     .IO             (DQ[i]              ),
            //!     .O              (dq_ibuf[i]         )
            //! );

            IOBUF u_dq_iobuf (
               .O       (dq_ibuf[i]     ),   // 1-bit output: Buffer output
               .I       (dq_odelay[i]   ),   // 1-bit input: Buffer input
               .IO      (DQ[i]          ), // 1-bit inout: Buffer inout (connect directly to top-level port)
               .T       (dq_oe[i]    )    // 1-bit input: 3-state enable input
            );

            idelay3_inst #(
                .DELAY_TYPE     ("VAR_LOAD"      ),
                .REFCLK_FREQ    (REFCLK_FREQ     )
            )u_dq_idelay(
                .CLK            (clkdiv             ),
                .RST            (~rst_n             ),
                .CNTVALUEIN     (cnt_idelay_dq      ),
                .EN_VTC         (envtc_idelay_dq    ),
                .LOAD           (ld_idelay_dq       ),
                .DATAIN         (                   ),  //no use
                .IDATAIN        (dq_ibuf[i]         ),
                .DATAOUT        (dq_idelay[i]       )
            );

            iserdese3_inst u_dq_iserdese(
               //.CLKx2   (clk2                ),
               .CLK     (clk                ),
               .CLKDIV  (clkdiv             ),
               .RST     (~rst_n             ),
               .D       (dq_idelay[i]       ),
               .Q0      (dq_phy_rdata[i+8*7]),
               .Q1      (dq_phy_rdata[i+8*6]),
               .Q2      (dq_phy_rdata[i+8*5]),
               .Q3      (dq_phy_rdata[i+8*4]),
               .Q4      (dq_phy_rdata[i+8*3]),
               .Q5      (dq_phy_rdata[i+8*2]),
               .Q6      (dq_phy_rdata[i+8*1]),
               .Q7      (dq_phy_rdata[i+8*0])
            );
        end
    endgenerate

    //--------------------------- DM  ---------------------------
    wire [7:0] dm_wdata_latch;
    wire [7:0] dm_wdata_new;
    dff_pipe #( .DWIDTH(8)) u_dm_wdata_latch ( .clk(clkdiv), .rst_n(rst_n), .en(1'b1), .din(dm_wdata      ), .dout(dm_wdata_latch) );
    assign dm_wdata_new = {dm_wdata_latch[0],dm_wdata[7:1]};

    oserdese3_inst u_dm_oserdese(
        //.CLKx2          (clk2               ),
        .CLK            (clk                ),
        .CLKDIV         (clkdiv             ),
        .RST            (~rst_n             ),
        .D7             (dm_wdata_new[0]        ),
        .D6             (dm_wdata_new[1]        ),
        .D5             (dm_wdata_new[2]        ),
        .D4             (dm_wdata_new[3]        ),
        .D3             (dm_wdata_new[4]        ),
        .D2             (dm_wdata_new[5]        ),
        .D1             (dm_wdata_new[6]        ),
        .D0             (dm_wdata_new[7]        ),
        .T              (dqs_oe_pre         ),
        .OQ             (dm_oserdese        ),
        .T_OUT          (dm_oe               )
    );

    //dff_pipe #( .DWIDTH(1)) u_dm_odelay ( .clk(clk2),   .rst_n(rst_n), .en(1'b1), .din(dm_oserdese ), .dout(dm_odelay   ) );
    odelay3_inst #(
       .DELAY_TYPE     ("FIXED"         ),
       .DELAY_VALUE    (DELAY_VALUE     ),
       .REFCLK_FREQ    (REFCLK_FREQ     )
    )u_dm_odelay(
       .CLK            (clkdiv             ),
       .RST            (~rst_n             ),
       .CNTVALUEIN     (9'h0    ),
       .EN_VTC         (1'b1    ),
       .LOAD           (1'b0    ),
       .ODATAIN        (dm_oserdese        ),
       .DATAOUT        (dm_odelay          )
    );

    IOBUF u_dm_iobuf (
       .O       (dm_ibuf     ),   // 1-bit output: Buffer output
       .I       (dm_odelay   ),   // 1-bit input: Buffer input
       .IO      (DBI_DM_n          ), // 1-bit inout: Buffer inout (connect directly to top-level port)
       .T       (dm_oe       )    // 1-bit input: 3-state enable input
    );

    //! idelay3_inst #(
    //!     .DELAY_TYPE     ("VAR_LOAD"         )
    //! )u_dq_idelay(
    //!     .CLK            (clkdiv             ),
    //!     .RST            (~rst_n             ),
    //!     .CNTVALUEIN     (cnt_idelay_dq      ),
    //!     .EN_VTC         (envtc_idelay_dq    ),
    //!     .LOAD           (ld_idelay_dq       ),
    //!     .DATAIN         (                   ),  //no use
    //!     .IDATAIN        (dq_ibuf[i]         ),
    //!     .DATAOUT        (dq_idelay[i]       )
    //! );
    //! iserdese3_inst u_dq_iserdese(
    //!    //.CLKx2   (clk2                ),
    //!    .CLK     (clk                ),
    //!    .CLKDIV  (clkdiv             ),
    //!    .RST     (~rst_n             ),
    //!    .D       (dq_idelay[i]       ),
    //!    .Q0      (dq_phy_rdata[i+8*7]),
    //!    .Q1      (dq_phy_rdata[i+8*6]),
    //!    .Q2      (dq_phy_rdata[i+8*5]),
    //!    .Q3      (dq_phy_rdata[i+8*4]),
    //!    .Q4      (dq_phy_rdata[i+8*3]),
    //!    .Q5      (dq_phy_rdata[i+8*2]),
    //!    .Q6      (dq_phy_rdata[i+8*1]),
    //!    .Q7      (dq_phy_rdata[i+8*0])
    //! );
    //--------------------------- DQS ---------------------------

    oserdese3_inst#(
        .INIT   (1'b1          )
    ) u_dqs_oserdese(
        .CLK    (clk           ),
        .CLKDIV (clkdiv        ),
        .RST    (~rst_n        ),
        .D7     (dqs_wdata[0]  ),
        .D6     (dqs_wdata[1]  ),
        .D5     (dqs_wdata[2]  ),
        .D4     (dqs_wdata[3]  ),
        .D3     (dqs_wdata[4]  ),
        .D2     (dqs_wdata[5]  ),
        .D1     (dqs_wdata[6]  ),
        .D0     (dqs_wdata[7]  ),
        .T      (dqs_oe_pre    ),
        .OQ     (dqs_oserdese  ),
        .T_OUT  (dqs_oe        )
    );

    odelay3_inst #(
        .DELAY_TYPE     ("VAR_LOAD"      ),
        .REFCLK_FREQ    (REFCLK_FREQ     )
    )u_dqs_odelay(
        .CLK            (clkdiv             ),
        .RST            (~rst_n             ),
        .CNTVALUEIN     (cnt_odelay_dqs     ),
        .EN_VTC         (envtc_odelay_dqs   ),
        .LOAD           (ld_odelay_dqs      ),
        .ODATAIN        (dqs_oserdese       ),
        .DATAOUT        (dqs_odelay         )
    );
    //assign dqs_odelay = dqs_oserdese;

    IOBUFDS u_dqs_iobuf (
        .O      (dqs_ibuf   ),      // 1-bit output: Buffer output
        .I      (dqs_odelay ),      // 1-bit input: Buffer input
        .IO     (DQS_T      ),      // 1-bit inout: Diff_p inout (connect directly to top-level port)
        .IOB    (DQS_C      ),      // 1-bit inout: Diff_n inout (connect directly to top-level port)
        .T      (dqs_oe      )       // 1-bit input: 3-state enable input
    );

    idelay3_inst #(
        .DELAY_TYPE     ("VAR_LOAD"      ),
        .REFCLK_FREQ    (REFCLK_FREQ     )
    )u_dqs_idelay(
        .CLK            (clkdiv             ),
        .RST            (~rst_n             ),
        .CNTVALUEIN     (cnt_idelay_dqs     ),
        .EN_VTC         (envtc_idelay_dqs   ),
        .LOAD           (ld_idelay_dqs      ),
        .DATAIN         (                   ),  //no use
        .IDATAIN        (dqs_ibuf           ),
        .DATAOUT        (dqs_idelay         )
    );

    iserdese3_inst u_dqs_iserdese(
       //.CLKx2   (clk2                ),
       .CLK     (clk                 ),
       .CLKDIV  (clkdiv              ),
       .RST     (~rst_n              ),
       .D       (dqs_idelay          ),
       .Q0      (dqs_phy_rdata[7]    ),
       .Q1      (dqs_phy_rdata[6]    ),
       .Q2      (dqs_phy_rdata[5]    ),
       .Q3      (dqs_phy_rdata[4]    ),
       .Q4      (dqs_phy_rdata[3]    ),
       .Q5      (dqs_phy_rdata[2]    ),
       .Q6      (dqs_phy_rdata[1]    ),
       .Q7      (dqs_phy_rdata[0]    )
    );

    //--------------------------- CA ---------------------------
    wire [23:0] CA_OSERDESE_latch;
    wire [47:0] CA_OSERDESE_in_new;
    dff_pipe #( .DWIDTH(48)) u_ca_oserdese_pipe ( .clk(clkdiv),   .rst_n(rst_n), .en(1'b1), .din(CA_OSERDESE_in), .dout(CA_OSERDESE_latch) );
    assign CA_OSERDESE_in_new = {CA_OSERDESE_latch[5:0],CA_OSERDESE_in[23:18],CA_OSERDESE_in[23:18],CA_OSERDESE_in[17:12],CA_OSERDESE_in[17:12],CA_OSERDESE_in[11:6],CA_OSERDESE_in[11:6],CA_OSERDESE_in[5:0]};

    generate
        for(i = 0;i < 6;i = i + 1)begin:ca_block
            oserdese3_inst#(
                .INIT   (1'b1               )
            ) u_ca_oserdese(
                .CLK    (clk                ),
                .CLKDIV (clkdiv             ),
                .RST    (~rst_n             ),
                .D7     (CA_OSERDESE_in_new[i + 6*0]  ),
                .D6     (CA_OSERDESE_in_new[i + 6*1]  ),
                .D5     (CA_OSERDESE_in_new[i + 6*2]  ),
                .D4     (CA_OSERDESE_in_new[i + 6*3]  ),
                .D3     (CA_OSERDESE_in_new[i + 6*4]  ),
                .D2     (CA_OSERDESE_in_new[i + 6*5]  ),
                .D1     (CA_OSERDESE_in_new[i + 6*6]  ),
                .D0     (CA_OSERDESE_in_new[i + 6*7]  ),
                .T      (1'b1),
                .OQ     (ca_oserdese[i]     )
            );    

            odelay3_inst #(
                .DELAY_FORMAT   ("TIME"          ),
                .DELAY_TYPE     ("VAR_LOAD"      ),
                .REFCLK_FREQ    (REFCLK_FREQ     )
            )u_ca_odelay(
                .CLK            (clkdiv             ),
                .RST            (~rst_n             ),
                .CNTVALUEIN     (cnt_odelay_ca      ),
                .EN_VTC         (envtc_odelay_ca    ),
                .LOAD           (ld_odelay_ca       ),
                .ODATAIN        (ca_oserdese[i]     ),
                .DATAOUT        (ca_odelay[i]       )
            );

            OBUF CA_OBUF (.I(ca_odelay[i]), .O(CA[i]) );
        end
    endgenerate

    //--------------------------- CS ---------------------------
    wire [3:0] CSn_OSERDESE_latch;
    wire [7:0] CSn_OSERDESE_in_new;
    dff_pipe #( .DWIDTH(4)) u_cs_oserdese_pipe ( .clk(clkdiv),   .rst_n(rst_n), .en(1'b1), .din(CSn_OSERDESE_in), .dout(CSn_OSERDESE_latch) );
    assign CSn_OSERDESE_in_new = {CSn_OSERDESE_latch[0],CSn_OSERDESE_in[3],CSn_OSERDESE_in[3],CSn_OSERDESE_in[2],CSn_OSERDESE_in[2],CSn_OSERDESE_in[1],CSn_OSERDESE_in[1],CSn_OSERDESE_in[0]};

    oserdese3_inst#(
        .INIT   (1'b1               )
    ) u_cs_oserdese(
        .CLK    (clk                ),
        .CLKDIV (clkdiv             ),
        .RST    (~rst_n             ),
        .D7     (CSn_OSERDESE_in_new[0]  ),
        .D6     (CSn_OSERDESE_in_new[1]  ),
        .D5     (CSn_OSERDESE_in_new[2]  ),
        .D4     (CSn_OSERDESE_in_new[3]  ),
        .D3     (CSn_OSERDESE_in_new[4]  ),
        .D2     (CSn_OSERDESE_in_new[5]  ),
        .D1     (CSn_OSERDESE_in_new[6]  ),
        .D0     (CSn_OSERDESE_in_new[7]  ),
        .T      (1'b1),
        .OQ     (cs_oserdese         )
    ); 

    odelay3_inst #(
       .DELAY_TYPE     ("VAR_LOAD"      ),
       .REFCLK_FREQ    (REFCLK_FREQ     )
    )u_cs_odelay(
       .CLK            (clkdiv             ),
       .RST            (~rst_n             ),
       .CNTVALUEIN     (cnt_odelay_cs      ),
       .EN_VTC         (envtc_odelay_cs    ),
       .LOAD           (ld_odelay_cs       ),
       .ODATAIN        (cs_oserdese        ),
       .DATAOUT        (cs_odelay          )
    );

    OBUF CSn_OBUF (.I(cs_odelay), .O(CS_n) );

endmodule