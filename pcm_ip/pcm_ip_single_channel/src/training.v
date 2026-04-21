// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-05-15
// version: 1.0
// description: relaize training mode
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-05-15  | first version          
// 1.1      | 2025-06-04  | add WL training, modify cnt_done logic
// 2.0      | 2025-06-16  | modify data width to 8to1
// --------------------------------------------------------------------------

/* @wavedrom basic training timing
{signal: [
  {name: 'CK',           wave: 'p...|.......|......|......|...|..',period:1},
  {name: 'cstm_req',     wave: '010.|.......|......|......|...|..',period:1},
  {name: 'cstm_ack',     wave: '0...|.......|......|......|...|10',period:1},
  {},
  {name: 'state',        wave: '=.=.|....=..|...=..|...=..|...|.=',data:['IDLE','ENTER','CHECK0','CHECK1','EXIT','IDLE'],period:1},
  {},
  {name: 'cnt_target',   wave: '=.=.|....=..|......|...=..|...|.=',data:['0','t_CSTM_ENTRY-1','t_CSTM_VALID-x','tCSTM_EXIT'],period:1},
  {name: 'cnt',          wave: '=...|.====..|.===..|.===..|.==|==',data:['0','1','2','3','0','1','2','0','1','2','0','1','','d','0'],period:1},
  {name: 'cnt_done',     wave: '0...|...10..|..10..|..10..|...|10',period:1},
  {},
  ['cmd_trans',
  {name: 'trans_req',    wave: '0.10|.....10|....10|....10|...|..',period:1},
  {name: 'trans_done',   wave: '0...|10.....|10....|10....|10.|..',period:1},
  {name: 'CA_parallel',  wave: '=.3=|.....4=|....5=|....6=|...|..',data:['fff','','7f','','7f','','7f','','7f'],period:1},
  {name: 'CSn_parallel', wave: '=.==|.....==|....==|....==|...|..',data:['fff','007','fff','00f','fff','00f','fff','007','fff'],period:1},
  ],
  ]}
*/

// TBD: CSTM输出的DQ有效长度是多长，如果在输出期间再次发送读命令怎么办？
module training#(
    parameter   DATA_WIDTH          = 64            ,
    parameter   DQS_WIDTH           = 8             ,
    parameter   CK_FREQ             = 100000000           , // unit: Hz
    parameter   CK_PERIOD           = 1000000000/CK_FREQ  , // unit: ns
    parameter   CLK_RATIO           = 4               // CK/sys_clk ratio
)(
    input                           clk             ,
    input                           rst_n           ,

    // traning req
    input                           cstm_req        , // need posedge input , only 1T high time
    input                           catm_req        ,
    input                           wl_req          ,

    // traning done
    output                          cstm_ack        ,
    output                          catm_ack        ,
    output                          wl_ack          ,

    // connect with cmd_trans
    input                           trans_start     ,
    input                           trans_valid     ,
    input                           trans_done      ,
    output reg  [71:0]              CA_parallel     ,
    output reg  [11:0]              CSn_parallel    ,
    output reg                      trans_req       ,

    // connect with data_proc
    output reg  [DATA_WIDTH-1:0]    dq_wdata        ,
    output reg                      dq_wvalid       ,
    output reg  [DQS_WIDTH-1:0]     dqs_wdata       ,
    output reg  [DQS_WIDTH-1:0]     dqs_wvalid      ,

    // connect with dara_proc
    input       [DATA_WIDTH-1:0]    dq_rdata        ,
    input                           dq_rvalid       ,

    output      [8:0]               cnt_delay       ,
    output                          ld_odelay_ca    ,
    output                          ld_odelay_cs    ,
    output                          ld_odelay_dqs   ,
    output                          envtc_odelay_ca ,
    output                          envtc_odelay_cs ,
    output                          envtc_odelay_dqs
);
    //-------------------- parameter declare ------------------------
    `include "pcm_ctrl_head.vh"
    //`CMD_DECLARE

    // cnt target
    parameter   T_CA_TRANS          = 2                                             ; // 2 clk: CA_parallel valid -> CA pad valid time; depend on serdeses delay  --- TBD
    //! parameter   T_CSTM_ENTRY        = $ceil(16/CLK_RATIO)                               ; // 16tck:
    //! parameter   T_CATM_ENTRY        = $ceil(33/CLK_RATIO) + $ceil(25/CK_PERIOD) - 1'b1  ; // 33 + ceil(25ns/tck) tck
    //! parameter   T_CSTM_VALID        = $ceil(10/CK_PERIOD) + 4                           ; // 10ns
    //! parameter   T_CAT_WAIT          = $ceil(52/CLK_RATIO) + $ceil(12/CK_PERIOD)         ; // 52 + ceil(12ns/tck) tck
    //! parameter   T_CSTM_EXIT         = $ceil(50/CLK_RATIO)                               ; // 50tck
    //! parameter   T_CATM_EXIT         = $ceil(16/CLK_RATIO)                               ; // 16tck
    //! parameter   T_CAT_RXS           = $floor(20/CLK_RATIO)                              ; // 0~20 tck
    //! parameter   T_CAT_RXH           = $rtoi($ceil((10'd42 + $ceil(5.0 / CK_PERIOD) - 20) / CLK_RATIO)); // 32 + ceil(5ns/tck) - tCAT_RXS  tck
    //! parameter   T_WLDQSEN           = $rtoi($ceil(25/CLK_RATIO) - 1'b1)                 ; // 25tck:  -1 due to dqs_wdata to DQS has delay   
    //! parameter   T_WLMRD             = $ceil(40/CLK_RATIO) - 1'b1                        ; // 40tck:  the second -1 due to dq_wdata to DQ has delay
    //! parameter   T_WLO               = $ceil(9.5/CLK_RATIO)                              ; // 9.5tck: add delay due to TWLMRD decrease
    //! parameter   T_WLOE              = $ceil(1/CLK_RATIO) +1'b1                          ; // 1tck
    parameter   T_CSTM_ENTRY        = 5     ;
    parameter   T_CATM_ENTRY        = 8     ;
    parameter   T_CSTM_VALID        = 5     ;
    parameter   T_CSTM_EXIT         = 13    ;
    parameter   T_CATM_EXIT         = 5     ;
    parameter   T_CAT_RXS           = 6     ;
    parameter   T_CAT_RXH           = 7     ;
    parameter   T_CAT_WAIT          = 15    ; // TBD: 14
    parameter   T_WLDQSEN           = 6     ;
    parameter   T_WLMRD             = 10    ;
    parameter   T_WLO               = 4     ;
    parameter   T_WLOE              = 2     ;
    parameter   CNT_LEN             = 10                         ; //TBD
    // fsm param        
    parameter   IDLE                = 3'd0                      ;
    parameter   ENTER               = 3'd1                      ;
    parameter   CHECK0              = 3'd2                      ;
    parameter   CHECK1              = 3'd3                      ;
    parameter   EXIT                = 3'd4                      ;
    // catm
    parameter   CATM_DATA           = 6'h0                      ;
    parameter   ALLF                = 64'hffff_ffff_ffff_ffff   ; // all 1 parameter
    //---------------------- signal declare -------------------------
    wire                            cstm_req_latch              ; // pullup during whole cstm
    wire                            catm_req_latch              ; // pullup during whole catm
    wire                            wl_req_latch                ; // pullup during whole wl
    wire                            traning_req                 ; // all traning request
    reg                             trans_cnt                   ; // help control Cx_parallel output more than 8tck data
    wire    [DATA_WIDTH-1:0]        data_mask                   ; // used in CATM: DQ[7:6] not care in catm
    wire                            catm_pass                   ; // catm pass concdition
    // cnt
    reg     [CNT_LEN-1:0]           cnt                         ;
    reg     [CNT_LEN-1:0]           cnt_target                  ;
    reg                             cnt_done                    ;
    reg     [CNT_LEN-1:0]           cat_rxh_cnt                 ;
    reg                             cat_rxh_done                ;
    reg                             cat_rxh_busy                ; // cat_rxh_cnt is working

    // fsm
    wire                            check0,check1               ;
    reg                             check_pass,check_fail       ;
    reg     [2:0]                   state                       ;
    reg     [2:0]                   nxt_state                   ;
    reg                             train_fail                  ;

    // ack
    wire                            cstm_ack_pre                ;
    wire                            catm_ack_pre                ;
    wire                            wl_ack_pre                  ;
    wire                            delay_cmd_rdy               ;

    // delay_cmd signal
    reg     [8:0]                   delay_cnt_pre               ;
    wire                            en_vtc                      ;
    wire                            ld_delay                    ;
//---------------------------------------------------------------

// req latch
dff_latch #(1) u_cstm_req_latch ( .clk(clk), .rst_n(rst_n), .set(cstm_req), .clr(cstm_ack), .din(1'b1), .dout(cstm_req_latch) );
dff_latch #(1) u_catm_req_latch ( .clk(clk), .rst_n(rst_n), .set(catm_req), .clr(catm_ack), .din(1'b1), .dout(catm_req_latch) );
dff_latch #(1) u_wl_req_latch   ( .clk(clk), .rst_n(rst_n), .set(wl_req  ), .clr(wl_ack  ), .din(1'b1), .dout(wl_req_latch  ) );

assign traning_req = cstm_req || catm_req || wl_req;

assign data_mask = 64'h3f3f_3f3f_3f3f_3f3f; // DQ[7:6] not care in catm
assign catm_pass = ( (dq_rdata ^ {16{2'h3,CATM_DATA}}) & data_mask ) == 64'h0;
// ----------------- check condition -----------------
assign check0 = cstm_req_latch ? (dq_rdata == 64'h0) : // first condition
                catm_req_latch ? (~catm_pass       ) :
                wl_req_latch   ? (dq_rdata == 64'h0) : 1'b0;  //TBD
          
assign check1 = cstm_req_latch ? (dq_rdata != 64'h0) :  // second condition
                catm_req_latch ? (catm_pass        ) : 
                wl_req_latch   ? (dq_rdata == 64'hffff_ffff_ffff_ffff) : 1'b0;

always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        check_pass  <= 1'b0;
        check_fail  <= 1'b0;
    end else if(cnt_done) begin
        // note: check_pass/fail only pullup 1T: check_pass/fail pullup only when itselif is 0; cnt_done will clear after check_pass/fail
        if( ~check_fail && (((state == CHECK0) && check1) || ( (state == CHECK1) && check0)) )begin                // TBD
            check_fail <= 1'b1;
            check_pass <= 1'b0;
        end else if( ~check_pass && (((state == CHECK0) && check0) || ( (state == CHECK1) && check1)) )begin
            check_pass <= 1'b1;
            check_fail <= 1'b0;
        end else begin
            check_pass <= 1'b0;
            check_fail <= 1'b0;
        end
    end
    else begin
        check_pass <= 1'b0;
        check_fail <= 1'b0;
    end 
end

//------------------ main fsm ------------------
always @(posedge clk or negedge rst_n) begin
    if(~rst_n)
        state <= IDLE;
    else
        state <= nxt_state;
end

always @(*) begin
    case(state)
        IDLE: begin
            if(traning_req)
                nxt_state = ENTER;
            else
                nxt_state = IDLE;
        end
        ENTER: begin
            if(cnt_done)
                nxt_state = CHECK0;
            else
                nxt_state = ENTER;
        end
        CHECK0: begin
            if( check_pass )
                nxt_state = CHECK1;
            `ifdef TIMEOUT
                else if(train_fail)
                    nxt_state = IDLE;
            `endif
            else
                nxt_state = CHECK0;
        end
        CHECK1: begin
            if( check_pass )
                nxt_state = EXIT;
            `ifdef TIMEOUT
                else if(train_fail)
                    nxt_state = IDLE;
            `endif
            else
                nxt_state = CHECK1;
        end
        EXIT: begin
            if(cnt_done)
                nxt_state = IDLE;
            else
                nxt_state = EXIT;
        end
        default:  nxt_state = IDLE;
    endcase
end

// cnt releaize
always @(posedge clk or negedge rst_n) begin
    if(~rst_n)
        cnt_target <= 10'h0;
    else if( (state == IDLE) && (nxt_state == ENTER) ) begin                        // enter training mode, delay time = T_XXXX_ENTRY
        if(cstm_req || cstm_req_latch)
            cnt_target <= T_CSTM_ENTRY ; 
        else if(catm_req || catm_req_latch)
            cnt_target <= T_CATM_ENTRY + T_CAT_RXS;
        else if(wl_req || wl_req_latch)
            cnt_target <= T_WLMRD;
        else
            cnt_target <= 32'h0;
    end else if( (nxt_state == CHECK0) || (nxt_state == CHECK1) ) begin             // transfrom training sequence, delay cnt equal to read valid time
        if(cstm_req_latch)
            cnt_target <= T_CSTM_VALID ; 
        else if(catm_req_latch)
            cnt_target <= T_CAT_WAIT;
        else if(wl_req_latch)
            cnt_target <= T_WLO + T_WLOE;
    end else if( (state == CHECK1) && (nxt_state == EXIT) ) begin                    // exit training mode, delay time = T_XXXX_EXIT
        if(cstm_req_latch)
            cnt_target <= T_CSTM_EXIT;
        else if(catm_req_latch)
            cnt_target <= T_CATM_EXIT;
        else if(wl_req_latch)
            cnt_target <= 10'h1;                                                     // no delay because exit WL mode need top module to finish
    end
end

assign cnt_clr =  (state == IDLE) || (check_pass && (state == CHECK1) );  // nxt_state = EXIT: cnt will restart
// TBD: whether delay count start from trans end or trans start; control signal should change for this
// TBD: there is a risk in CATM mode: if trans_done later than cat_rxh_done
//-------------------------------          cstm train                              catm but ~check state
assign cnt_start = ( trans_done && ( (cstm_req_latch && delay_cmd_rdy) || (state == ENTER) || (state == EXIT)) )
                || (catm_req_latch && cat_rxh_done)         // catm check state need special process
               // || (wl_req_latch && ( (state == ENTER) || (state == EXIT) || trans_done ) );
                || (wl_req_latch && delay_cmd_rdy);

always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        cnt <= 10'h0;
        cnt_done <= 1'b0;
    end else if(cnt_clr) begin
        cnt <= 10'h0;
        cnt_done <= 1'b0;
    end else if(cnt == cnt_target-1) begin
        cnt_done <= 1'b1;
        cnt <= cnt + 1;
    end else if(cnt == cnt_target) begin
        cnt_done <= 1'b1;
        if( (state != nxt_state ) || check_pass || check_fail) begin
            cnt <= 10'h0;
            cnt_done <= 1'b0;
        end
    end else if(cnt_start ) begin       
        cnt <= cnt + 1'b1;
        cnt_done <= 1'b0;
    end else if(cnt != 10'h0)begin
        cnt <= cnt + 1'b1;
    end
end

// cnt rxh 
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        cat_rxh_cnt <= 10'h0;
        cat_rxh_done <= 1'b0;
        cat_rxh_busy <= 1'b0;
    end else if(cat_rxh_cnt == T_CAT_RXH) begin
        cat_rxh_cnt <= 10'h0;
        cat_rxh_done <= 1'b0;
        cat_rxh_busy <= 1'b0;
     end else if(cat_rxh_cnt == T_CAT_RXH - 10'h1) begin
        cat_rxh_done <= 1'b1;
        cat_rxh_cnt <= cat_rxh_cnt + 10'h1;
    end else if((catm_req_latch && dq_wvalid && trans_req) || (cat_rxh_cnt != 10'h0) ) begin
        cat_rxh_cnt <= cat_rxh_cnt + 10'h1;
        cat_rxh_done <= 1'b0;
        cat_rxh_busy <= 1'b1;
    end
end
//---------------- signal for cmd_trans/data_proc ----------------
// main control of CA/CS_n parallel  and DQ/DQS output
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        trans_req <= 1'b0;
        CA_parallel <= 72'h0;
        CSn_parallel <= 12'h0;
        dq_wdata <= 64'h0;
        dq_wvalid <= 1'b0;
    end else if( (state == IDLE) && (nxt_state == ENTER) )begin       // enter training mode
        if(cstm_req) begin           
            trans_req <= 1'b1;                                        //  TBD: only one valid tCK data?
            CA_parallel <= {CSTE_CMD,24'h820820};
            CSn_parallel <= 12'h000;
        end else if(catm_req) begin
            trans_req <= 1'b1;
            CA_parallel <= {CATE_CMD,24'h8b_ffff};
            CSn_parallel <= 12'h00f;
        end
    end else if( (cnt == 10'h0) && delay_cmd_rdy && ( (nxt_state==CHECK0) || (nxt_state==CHECK1) ) ) begin    // transform training sequence as long as nxt_state is CHECK      
        if (~trans_req && ~trans_valid && ~cat_rxh_busy) begin                       // 1st trans
            if(cstm_req_latch) begin
                trans_req <= 1'b1;
                CA_parallel <= {INVALID_CMD,24'hff_ffff};                                 // TBD: whether trans 8tck data or 9tck
                CSn_parallel <= 12'hf7f;
            end else if(catm_req_latch) begin                                             // TBD: only 1tCK??
                trans_req <= 1'b1;
                CA_parallel <= {{8{CATM_DATA}},24'hff_ffff};                     // max configure CA valid data length is 8tCK;  CA[5:0] = 111111, total 1T
                CSn_parallel <= 12'h00f;        //TBD
                dq_wdata <= 64'hffff_ffff_ffff_ffff;                                                //TBD: DQ[7:5] = 0, continue 2tck
                dq_wvalid <= 1'b1;
            end
        end else if(trans_req)begin                                                  // close CA/CS_n output
            trans_req <= 1'b0;
            CA_parallel <= {INVALID_CMD,24'hff_ffff};
            CSn_parallel <= 12'hfff;
        end else if(cat_rxh_done) begin                         // cat_rxh finish                          
            dq_wdata <= ALLF[DATA_WIDTH-1:0];
            dq_wvalid <= 1'b0;
        end else if(cat_rxh_busy) begin                                // CATM speical procees, trans data not only once   
            dq_wdata <= 64'hffff_ffff_ffff_ffff; 
            dq_wvalid <= 1'b1;
        end
    end else if( (state == CHECK1) && (nxt_state == EXIT) ) begin      // exit training mode
        trans_req <= 1'b1;
        if(cstm_req_latch) begin
            //   TBD: only one valid tCK data?
            CA_parallel <= {CSTX_CMD,24'h87_ffff};
            CSn_parallel <= 12'h00f;     
        end else if(catm_req_latch) begin
            CA_parallel <= {CSTX_CMD,24'hff_ffff};          // TBD: 8tck whether enough
            CSn_parallel <= 12'h00f;
        end
    end else begin
        trans_req <= 1'b0;
        CA_parallel <= {INVALID_CMD,24'hff_ffff};
        CSn_parallel <= 12'hfff;
        dq_wdata <= ALLF[DATA_WIDTH-1:0];
        dq_wvalid <= 1'b0;
    end
end

// DQS output when wl training mode
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        dqs_wdata <= 8'h0;
        dqs_wvalid <= 8'h0;
    end else if( wl_req_latch && ( (((state == ENTER) && (nxt_state == CHECK0))) || check_fail || (check_pass && (state == CHECK0)) ) )begin        // trans DQS posedge
        dqs_wdata <= 8'h80;
        dqs_wvalid <= 8'hff;
    end else if( wl_req_latch && (state == ENTER) && (cnt == T_WLDQSEN) ) begin                                 // trans DQS low edge first part
        dqs_wdata <= 8'h0;                                                                                     
        dqs_wvalid <= 8'h7f;                                                                                   // note:valid need wait 1T, otherwise DQS will appear glitch
    end else if( wl_req_latch && (state == ENTER) && (cnt > T_WLDQSEN) ) begin                                 // trans DQS low edge first part
        dqs_wdata <= 8'h0;                                                                                     
        dqs_wvalid <= 8'hff;                                                                                   // 8T all valid
    end else if( wl_req_latch && ((state == CHECK0) || (state == CHECK1)) ) begin                              // trans DQS low edge later
        dqs_wdata <= 8'h0;
        dqs_wvalid <= 8'hff;                                                                                   // 8T all valid 
    end else begin
    //end else if( ~wl_req_latch || (state == IDLE) || (state != EXIT ) ) begin                                 // invalid
        dqs_wdata <= 8'hff;
        dqs_wvalid <= 8'h0;
    end
end

// delay cnt output
wire delay_cmd_req;
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        delay_cnt_pre <= 32'h0;
        train_fail <= 1'b0;
    end else if(cstm_req || catm_req || wl_req) begin
        delay_cnt_pre <= 32'h0;
        train_fail <= 1'b0;
    end else if((delay_cnt_pre == 9'd511) && check_fail && ~train_fail) begin                       // delay to max value
        train_fail <= 1'b1;
    end else if( check_fail || (check_pass && (state == CHECK0) )) begin                         // CHECK0 state read 0/1 || CHECK1 state read 0;
        delay_cnt_pre <= delay_cnt_pre + 1'b1;
    end
end

assign delay_cmd_req = ( check_fail || (check_pass && (state == CHECK0) )) && delay_cmd_rdy;

delay_cmd u_delay_cmd(
    .clk            (clk            ),
    .rst_n          (rst_n          ),
    .cnt_in         (delay_cnt_pre  ),
    .delay_cmd_req  (delay_cmd_req  ),
    .delay_cmd_rdy  (delay_cmd_rdy  ),
    .cnt_delay      (cnt_delay      ),
    .en_vtc         (en_vtc         ),
    .ld_delay       (ld_delay       )
);

`ifdef TIMEOUT
    assign cstm_ack_pre = cstm_req_latch && ( ((state == EXIT) && (nxt_state == IDLE)) ||  train_fail );
    assign catm_ack_pre = catm_req_latch && ( ((state == EXIT) && (nxt_state == IDLE)) ||  train_fail );
    assign wl_ack_pre   = wl_req_latch   && ( ((state == EXIT) && (nxt_state == IDLE)) ||  train_fail );
`else
    assign cstm_ack_pre = cstm_req_latch && ( ((state == EXIT) && (nxt_state == IDLE)) ); //|| train_fail );
    assign catm_ack_pre = catm_req_latch && ( ((state == EXIT) && (nxt_state == IDLE)) ); //|| train_fail );
    assign wl_ack_pre   = wl_req_latch   && ( ((state == EXIT) && (nxt_state == IDLE)) ); //|| train_fail );
`endif

dff_pipe #( .DWIDTH(1)) u_cstm_ack ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(cstm_ack_pre), .dout(cstm_ack) );
dff_pipe #( .DWIDTH(1)) u_catm_ack ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(catm_ack_pre), .dout(catm_ack) );
dff_pipe #( .DWIDTH(1)) u_wl_ack   ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(wl_ack_pre),   .dout(wl_ack)   );

assign ld_odelay_ca  = ld_delay && catm_req_latch;
assign ld_odelay_cs  = ld_delay && cstm_req_latch;
assign ld_odelay_dqs = ld_delay && wl_req_latch;

assign envtc_odelay_ca  = en_vtc && catm_req_latch;
assign envtc_odelay_cs  = en_vtc && cstm_req_latch;
assign envtc_odelay_dqs = en_vtc && wl_req_latch;


endmodule //training

module delay_cmd#(
    parameter WAIT_TIME = 15        // TBD: >10
)(
    input               clk             ,
    input               rst_n           ,
    input       [8:0]   cnt_in          ,
    input               delay_cmd_req   ,
    output              delay_cmd_rdy   ,
    output reg  [8:0]   cnt_delay       ,
    output reg          en_vtc           ,
    output reg          ld_delay    
);

    wire cnt_max;
    reg [5:0] cnt;

    assign cnt_max = (cnt == (2*WAIT_TIME + 1'b1) );

    always @(posedge clk or negedge rst_n) begin
        if(~rst_n) begin
            cnt <= 6'h0;
        end else if(cnt_max) begin
            cnt <= 6'h0;
        end else if(delay_cmd_req || (cnt != 6'h0) ) begin
            cnt <= cnt + 1'b1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if(~rst_n) begin
            cnt_delay   <= 9'h0;
            en_vtc       <= 1'b0;
            ld_delay    <= 1'b0;
        end else if(delay_cmd_req) begin
            en_vtc       <= 1'b0;
        end else if(cnt == WAIT_TIME - 1'b1) begin
            cnt_delay   <= cnt_in;
        end else if(cnt == (WAIT_TIME) ) begin
            ld_delay    <= 1'b1;
        end else if(cnt_max) begin
            en_vtc       <= 1'b1; 
        end else if(cnt == 6'h0) begin
            en_vtc       <= 1'b1;
            ld_delay    <= 1'b0;
        end else begin
            ld_delay    <= 1'b0;  
        end
    end

    assign delay_cmd_rdy = (cnt == 6'h0);

endmodule