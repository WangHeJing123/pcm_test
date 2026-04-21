// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-04-27
// version: 1.0
// description: write and read controller
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-04-27  | first version, MRx_reg is TBD
// 1.1      | 2025-05-07  | add all MRx_reg    
// 1.2      | 2025-06-03  | add other no r/w req      
// 2.0      | 2025-06-16  | modify data width to 8to1
// 2.1      | 2025-08-06  | add rfifo control signal to port
// 2.2      | 2025-08-13  | add refresh write; 
//                        | modify pcm_addr map: choose addr[3:0] as bank ID, rather than addr[28:25]
// --------------------------------------------------------------------------

/* @wavedrom MRR contral timing
{signal: [
  	{name: 'CK', 			  wave: 'p...|..||..|..|....|...|..',period:1},
  ['input_ctrl',
    {name: 'mrr_req',         wave: '010.|..|10.|..|....|...|..',period:1},
    {name: 'trans_done',      wave: '0...|10|...|10|....|...|..',period:1},
    {name: 'addr',            wave: 'x3x.|..|4x.|..|....|...|..',period:1},
  ],

    {name: 'cmd_state',       wave: '=.=.|.=|.=.|.=|....|...|..',data:['IDLE','MRR','IDLE','NWR','IDLE'],period:1},                                                                    
    {name: 'data_state',      wave: '=......|...=.|.=...|.=.|.=',data:['IDLE','C0','IDLE','C1','IDLE'],period:1},
    
  ['delay_cnt',
    {name: 'mode_start',      wave: '0.10...|.....|.10..|...|..',period:1},
    {name: 'delay_cnt0',      wave: '=...==.|..===|==...|...|..',data: ['0','1','','RRL-1','0','','7','0'],period:1},
    {name: 'delay_cnt1',      wave: '=......|.....|...==|===|==',data: ['0','1','','WL-1','0','','7','0'],period:1},
    {name: 'rfifo_wdata',     wave: '=......|.....|..5=.|...|..',data: ['','',''],period:1},
  ],
  {},
  ['cmd_trans',
    {name: 'trans_req',       wave: '010.|..|10.|.......|...|..',period:1},
    {name: 'trans_start',     wave: '0.10|..|.10|.......|...|..',period:1},
    {name: 'trans_done',      wave: '0...|10|...|10.....|...|..',period:1},
    {name: 'trans_data',      wave: 'xx3.|.x|.4.|.x.....|...|..',period:1},
  ],
  ['data_proc',
    {name: 'data_wdata',      wave: '=......|.....|.....|..6|.=',period:1},
    {name: 'data_wvalid',     wave: '0......|.....|.....|..1|.0',period:1},
    {name: 'dqs_wdata',       wave: '=......|.....|.....|.==|.=',data: ['0','f','a','0'],period:1},
    {name: 'dqs_wvalid',      wave: '=......|.....|.....|.==|.=',data: ['0','8','f','0'],period:1},
  ],
],}
*/
/* @wavedrom MRR interface timing
{signal: [
  	{name: 'CK', 			  wave: 'p...|..||..|..|....|...|..',period:1},
  ['input_ctrl',
    {name: 'mrr_req',         wave: '010.|..|10.|..|....|...|..',period:1},
    {name: 'trans_done',      wave: '0...|10|...|10|....|...|..',period:1},
    {name: 'addr',            wave: 'x3x.|..|4x.|..|....|...|..',period:1},
  ],

    {name: 'cmd_state',       wave: '=.=.|.=|.=.|.=|....|...|..',data:['IDLE','MRR','IDLE','NWR','IDLE',],period:1},                                                                    
    {name: 'data_state',      wave: '=......|...=.|.=...|.=.|.=',data:['IDLE','C0','IDLE','C1','IDLE'],period:1},
    
  ['cmd_trans',
    {name: 'trans_req',       wave: '010.|..|10.|.......|...|..',period:1},
    {name: 'trans_done',      wave: '0...|10|...|10.....|...|..',period:1},
    {name: 'trans_data',      wave: 'xx3.|.x|.4.|.x.....|...|..',period:1},
  ],
  ['data_proc',
    {name: 'dq_wdata',        wave: '=......|.....|.....|..6|.=',period:1},
    {name: 'dq_wvalid',       wave: '0......|.....|.....|..1|.0',period:1},
    {name: 'dqs_wdata',       wave: '=......|.....|.....|.==|.=',data: ['0','f','a','0'],period:1},
    {name: 'dqs_wvalid',      wave: '=......|.....|.....|.==|.=',data: ['0','8','f','0'],period:1},
  ],
 
  {},
  ['out',
   {name: 'CA',   	wave: 'x.=.|.x|.=.|.x............',data: ['MRR','NWR',],period:1},
   {name: 'CS_n', 	wave: '1.0.|.1|.0.|.1............',period:1},
   {name: 'DQ',   	wave: 'x...|..|...|..........6|.=',period:1},                                                           
  ],
   {              node: '..A...B..C...D.....E.F',period:1,},
],
   edge:['A+B 8 tck','C+D 8 tck',]
}
*/
/* @wavedrom WL contral timing
{signal: [
  {name: 'CK_t', wave: 'p...|..|...|..',period:1},
  	{name: 'nwr_req',         wave: '010...|.......',period:1},
    {name: 'data_state',      wave: '=.....|..=.|.=',data:['IDLE','C0','IDLE',],period:1},
  ['delay_cnt',
    {name: 'mode_start',      wave: '0.10..........',period:1},
    {name: 'delay_cnt_state', wave: '=..=..|..=.|.=',data:['IDLE','WAIT','DATA','IDLE',],period:1},
    {name: 'cnt',             wave: '=...==|.===|==',data: ['0','1',,'WL-1','0','','15','0'],period:1}, 
  	{name: 'wait_finish',     wave: '0.....|.10.|..',period:1},  
  ],
  {},
  ['data_proc',  
    {name: 'dq_wdata',        wave: '=.....|..8=|=.',data: [,'',],period:1},
    {name: 'dq_wvalid',       wave: '0.....|..1.|0.',data: [,'v',],period:1},
  ],
],}
*/
/* @wavedrom dq_wvalid cnt logic
{signal: [
  {name: 'CLK_DIV4',           wave: 'P....',period:8},
  {name: 'dq_wdata',           wave: 'x45=.',data:['ABCDEFGH','IJKLMNOP'],period:8},
  {name: 'dq_valid',           wave: '01.0.',period:8},
  {name: 'CLK_DIV2',           wave: 'P.........',period:4},
  {name: 'dqs_wdata[3:0]',     wave: '=..=======',data:['f','f','a','a','a','a','b','f'],period:4},
  {name: 'dqs_c_wdata[3:0]',   wave: '=..=======',data:['f','c','5','5','5','5','7','f'],period:4},
  {},
  {name: 'dqs_wvalid_cnt',     wave: '=..======.',data:['0','1','2','2','2','1','0',,],period:4},
],
}
*/
module wr_ctrl#(
   parameter   DATA_WIDTH           = 64           ,  // data proc data width
   parameter   DQS_WIDTH            = 8            ,
   parameter   STRB_WIDTH           = 4
)(
   input                            clk            ,
   input                            rst_n          ,
   input                            axi_clk        ,
   input                            axi_rstn       ,

   // MRx_reg, include timing config and other information
   input       [8:0]                RRL            , // Register Read Latency. = MR0.[A12:A4]
   input       [3:0]                WL             , // Write Latency.         = MR2.[A6:A3]
   input       [8:0]                ARL            , // Array Read Latency.    = MR1.[A9:A1];  used in NRD & BRD
   input                            data_format    , // Data format.           = MR2.[A1]
   input                            WPream         , // Write Preamble.        = MR4.[A2]
   input                            RPream         , // Read Preamble.         = MR4.[A1]
   //xxxxx TBD
   input                            wfifo_flush    ,
   input                            rfifo_flush    ,
   // register config signal
   input                            mrr_req        ,
   input                            mrs_req        ,
   output reg                       cmd_ack        , // 1T high power time means 1 cmd done

   // all write req
   input                            nwr_req        ,
   input                            fwr_en         , // force write, combinate with other write req
   input                            vwr_req        ,
   input                            bwr_req        ,
   input                            rfw_req        ,

   // all read req
   input                            nrd_req        ,
   input                            vrd_req        ,
   input                            brd_req        ,//256byte

   input       [3:0]                bn             , // burst N; burst length = (N+1)*32B//0111

   // other req
   input                            zqcl_req       ,
   input                            zqcs_req       ,
   input                            setid_req      ,
   input                            selid_req      ,

   // mem addr
   input       [28:0]               mrr_addr       , // 4bit bank, 25bit addr:  BA[3:0] + ADDR[24:0]
   input       [28:0]               mrs_addr       ,
   input       [15:0]               mrs_data       ,  
   input       [28:0]               pcm_wr_addr    ,//
   input       [28:0]               pcm_rd_addr    ,
   input       [DATA_WIDTH-1:0]     pcm_wr_data    ,
   input       [STRB_WIDTH-1:0]     pcm_wr_strb    ,
   input                            pcm_wr_data_vld,
   output                           wfifo_full     ,
   input                            wlen           ,

   // mem rdata
   input                            rfifo_rden     ,
   output      [DATA_WIDTH-1:0]     rfifo_rdata    ,
   output                           rfifo_rvalid   ,
   output                           rfifo_empty    ,
   output                           rlen           ,

   // connect with cmd_trans module 
   input                            trans_start    ,
   input                            trans_valid    ,
   input                            trans_done     , // wr_ctrl don't need trans_done
   (* MARK_DEBUG="true" *)output reg  [71:0]               CA_parallel    ,
   (* MARK_DEBUG="true" *)output reg  [11:0]               CSn_parallel   ,
   (* MARK_DEBUG="true" *)output reg                       trans_req      ,

   // connect with data_proc
   (* MARK_DEBUG="true" *)output      [DATA_WIDTH-1:0]     dq_wdata       ,
   output      [STRB_WIDTH-1:0]     dm_wdata       , // wstrb, DM pin
   (* MARK_DEBUG="true" *)output                           dq_wvalid      ,
   (* MARK_DEBUG="true" *)output      [DQS_WIDTH-1:0]      dqs_wdata      ,
   (* MARK_DEBUG="true" *)output      [DQS_WIDTH-1:0]      dqs_wvalid     ,
   (* MARK_DEBUG="true" *)input       [DATA_WIDTH-1:0]     dq_rdata       ,
   (* MARK_DEBUG="true" *)input                            dq_rvalid

);

   // CMD parameter decare
   `include "pcm_ctrl_head.vh"
   //`CMD_DECLARE
   // FSM parameter decale
   parameter   IDLE              = 5'h0                           ;
   parameter   MRS               = 5'h1                           ;
   parameter   MRR               = 5'h2                           ;
   parameter   NWR               = 5'h3                           ;
   parameter   VWR               = 5'h6                           ;
   parameter   BWR               = 5'h7                           ;    
   parameter   BRD               = 5'h8                           ;
   parameter   VRD               = 5'h9                           ;
   parameter   NRD               = 5'hA                           ;
   parameter   RFW               = 5'hB                           ;
   parameter   ZQCL              = 5'hC                           ;
   parameter   ZQCS              = 5'hD                           ;
   parameter   SETID             = 5'hE                           ;
   parameter   SELID             = 5'hF                           ;
   parameter   DATA_IDLE         = 3'h0                           ;
   parameter   DATA_C0           = 3'h1                           ;
   parameter   DATA_C1           = 3'h2                           ;
   parameter   DATA_C2           = 3'h3                           ;
   parameter   DATA_C3           = 3'h4                           ;
   // other parameter decare
   parameter   CNT_LEN           = 32                             ; // max width of counter
   parameter   CNT_NUM           = 4                              ; // counter number
   parameter   DQ_RDATA_CNT_MAX  = (8*32) / DATA_WIDTH            ; // dq_rdata_cnt_max, depend on wdata width
   parameter   WFIFO_WIDTH       = DATA_WIDTH + STRB_WIDTH        ;

   //---------------------- signal declare -------------------------
   // cmd
   wire                          cmd_trans_req                    ;
   // counter signal
   reg   [CNT_LEN-1:0]           cnt_max                          ; // speicfy value depend on timing constraint
   reg   [$clog2(CNT_NUM)-1:0]   cmd_cnt                          ; // idicate cmd order number
   // data channel
   reg   [5:0]                   state_latch [0:CNT_NUM-1]        ; // latch last state, used to indicate current counter's meaning
   wire  [CNT_NUM-1:0]           mrr_req_latch                    ;
   wire  [CNT_NUM-1:0]           nwait_req_latch                  ; // no need wait data state cmd, include mrs/zqcl/zqcs/setid/selid
   wire  [CNT_NUM-1:0]           rd_req_latch                     ; // last cmd is read cmd,  signal depend on state_latch
   wire  [CNT_NUM-1:0]           brd_req_latch                    ;
   wire  [CNT_NUM-1:0]           wr_req_latch                     ;
   wire  [CNT_NUM-1:0]           bwr_req_latch                    ;
   // fifo control signal     
   wire                          wfifo_rden,wfifo_wren            ;
   wire                          wfifo_empty                      ;
   wire  [WFIFO_WIDTH-1:0]       wfifo_wdata                      ;
   wire  [WFIFO_WIDTH-1:0]       wfifo_rdata                      ;
   wire                          rfifo_wren                       ;
   wire                          rfifo_full                       ;
   wire  [DATA_WIDTH-1:0]        rfifo_wdata                      ;
   wire                          r_reg_fifo_rden,r_reg_fifo_wren  ;
   wire                          r_reg_fifo_full,r_reg_fifo_empty ;
   wire  [DATA_WIDTH-1:0]        r_reg_fifo_wdata                 ;
   wire  [DATA_WIDTH-1:0]        r_reg_fifo_rdata                 ;
   // data convert signal  ---- used for MRR
   wire                          format_err                       ; // data convert ouput format error
   wire  [15:0]                  dconv_data                       ; // data convert ouput data
   wire                          dconv_valid                      ; // data convert ouput valid
   wire                          dconv_done_pre                   ;
   // rd data cnt signal ----- used fot NRD/VRD/BRD
   reg   [3:0]                   dq_rdata_cnt                     ; // modify depend on wdata width
   reg   [3:0]                   brd_cnt                          ; // BRD counter
   wire                          dq_rdata_done                    ;
   wire                          brd_cnt_done                     ;
   // cmd fsm
   reg   [4:0]                   cmd_state                        ;  
   reg   [4:0]                   nxt_cmd_state                    ; 
   // data fsm
   reg   [2:0]                   data_state                       ;
   reg   [2:0]                   nxt_data_state                   ;
   reg   [2:0]                   data_state_latch                 ;
   //---------------------------------------------------------------

//-------------------- main fsm state ------------------------------

always @(posedge clk or negedge rst_n) begin
   if(~rst_n) 
      cmd_state <= IDLE;
   else
      cmd_state <= nxt_cmd_state;
end

always @(*) begin
   case(cmd_state)
      IDLE: begin
         if(mrs_req)
            nxt_cmd_state <= MRS;
         else if(mrr_req)
            nxt_cmd_state <= MRR;
         else if(nwr_req)
            nxt_cmd_state <= NWR;
         else if(vwr_req)
            nxt_cmd_state <= VWR;
         else if(bwr_req)
            nxt_cmd_state <= BWR;
         else if(brd_req)
            nxt_cmd_state <= BRD;
         else if(vrd_req)
            nxt_cmd_state <= VRD;
         else if(nrd_req)
            nxt_cmd_state <= NRD;
         else if(rfw_req)
            nxt_cmd_state <= RFW;
         else if(zqcl_req)
            nxt_cmd_state <= ZQCL;
         else if(zqcs_req)
            nxt_cmd_state <= ZQCS;
         else if(setid_req)
            nxt_cmd_state <= SETID;
         else if(selid_req)
            nxt_cmd_state <= SELID;
         else
            nxt_cmd_state <= IDLE;
      end
      MRS: begin
         if(trans_done)
            nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= MRS;
      end
      MRR: begin 
         if(trans_done)
            nxt_cmd_state = IDLE;
         else
           nxt_cmd_state = MRR;
      end
      NWR: begin
         if(trans_done)
            nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= NWR;
      end
      VWR: begin
         if(trans_done)
            nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= VWR;
      end
      BWR: begin
         if(trans_done)
            nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= BWR;
      end
      NRD: begin
         if(trans_done)
            nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= NRD;
      end
      VRD: begin
         if(trans_done)
            nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= VRD;
      end
      BRD: begin
         if(trans_done)
            nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= BRD;
      end
      RFW: begin
         if(trans_done)
            nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= RFW;
      end
      ZQCL: begin
         if(trans_done)
           nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= ZQCL;
      end
      ZQCS: begin 
         if(trans_done)
           nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= ZQCS;
      end
      SETID: begin
         if(trans_done)
           nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= SETID;
      end
      SELID: begin
         if(trans_done)
           nxt_cmd_state <= IDLE;
         else
           nxt_cmd_state <= SELID;
      end
      default: nxt_cmd_state = IDLE;
   endcase
end

// ---------------------- cmd channel ---------------------------
// cmd_trans signal
assign cmd_trans_req = mrr_req | mrs_req | nwr_req | vwr_req | bwr_req | rfw_req | brd_req | vrd_req | nrd_req | zqcl_req | zqcs_req | setid_req | selid_req;

// TBD: UOP value need check again
always @(posedge clk or negedge rst_n) begin
   if(~rst_n) begin
      CA_parallel <= 72'h0;
      trans_req <= 1'b0;
   end
   else if(cmd_trans_req) begin
      trans_req <= 1'b1;
      case(nxt_cmd_state)
         MRS: begin
            CA_parallel <= {MRS_CMD,mrs_addr[5:0],mrs_addr[11:6],mrs_addr[17:12],6'h00,mrs_data[5:0],mrs_data[11:6],2'h0,mrs_data[15:12],24'hff_ffff};
         end
         MRR: begin
            CA_parallel <= {MRR_CMD,mrr_addr[5:0],mrr_addr[11:6],mrr_addr[17:12],24'h000000,24'hff_ffff};
         end
         NWR: begin
            CA_parallel <= {NWR_CMD,pcm_wr_addr[27],pcm_wr_addr[28],pcm_wr_addr[3:0],pcm_wr_addr[15:10],pcm_wr_addr[26:21],6'h00,pcm_wr_addr[20],pcm_wr_addr[8:4],fwr_en,pcm_wr_addr[19:16],pcm_wr_addr[9],6'h02,24'hff_ffff};  // UOP[1:0] = 10 when NWR
         end
         VWR: begin                               
            CA_parallel <= {VWR_CMD,2'h0,pcm_wr_addr[3:0],13'h0,1'b1,22'h0,24'hff_ffff};                       // VWR only can opreate latch 1
         end
         BWR: begin
            CA_parallel <= {BWR_CMD,pcm_wr_addr[27],pcm_wr_addr[28],pcm_wr_addr[3:0],pcm_wr_addr[15:10],pcm_wr_addr[26:21],2'h0,bn[3:0],pcm_wr_addr[20],pcm_wr_addr[8:4],fwr_en,pcm_wr_addr[19:16],pcm_wr_addr[9],6'h00,24'hff_ffff};
         end
         RFW: begin
            CA_parallel <= {RFW_CMD,pcm_wr_addr[27],pcm_wr_addr[28],pcm_wr_addr[3:0],pcm_wr_addr[15:10],pcm_wr_addr[26:21],6'h00,pcm_wr_addr[20],pcm_wr_addr[8:4],1'b0,pcm_wr_addr[19:16],pcm_wr_addr[9],6'h00,24'hff_ffff};
         end
         NRD: begin
            CA_parallel <= {NRD_CMD,pcm_rd_addr[27],pcm_rd_addr[28],pcm_rd_addr[3:0],pcm_rd_addr[15:10],pcm_rd_addr[26:21],6'h00,pcm_rd_addr[20],pcm_rd_addr[8:4],1'b0,pcm_rd_addr[19:16],pcm_rd_addr[9],6'h00,24'hff_ffff};
         end
         VRD: begin
            CA_parallel <= {VRD_CMD,2'h0,pcm_rd_addr[3:0],13'h0,1'b1,22'h0,24'hff_ffff};
         end
         BRD: begin
            CA_parallel <= {BRD_CMD,pcm_rd_addr[27],pcm_rd_addr[28],pcm_rd_addr[3:0],pcm_rd_addr[15:10],pcm_rd_addr[26:21],2'h0,bn[3:0],pcm_rd_addr[20],pcm_rd_addr[8:4],1'b0,pcm_rd_addr[19:16],pcm_rd_addr[9],6'h00,24'hff_ffff};
         end
         ZQCL:begin
            CA_parallel <= {ZQCL_CMD,42'h0,24'hff_ffff};
         end
         ZQCS:begin
            CA_parallel <= {ZQCS_CMD,42'h0,24'hff_ffff};
         end
         SETID: begin
            CA_parallel <= {SETID_CMD,1'b0,mrr_addr[28:24],36'h0,24'hff_ffff};
         end
         SELID: begin
            CA_parallel <= {SELID_CMD,1'b0,5'h1f,36'h0,24'hff_ffff};        //select all f
         end
      endcase
   end
   else begin
      trans_req <= 1'b0;
      if(nxt_cmd_state == IDLE) begin        // CMD auto clear 0 
         CA_parallel <= 72'hff_ffff_ffff_ffff_ffff;
      end
   end
end

// CSn parallel
always @(posedge clk or negedge rst_n) begin
   if(~rst_n)
      CSn_parallel <= 12'h0;
   else if(cmd_trans_req)
      CSn_parallel <= 12'h0f;
   else
      CSn_parallel <= 12'hfff;
end

// cmd cnt
always @(posedge clk or negedge rst_n) begin
   if(~rst_n)
      cmd_cnt <= 0;
   else if(trans_start)
      cmd_cnt <= cmd_cnt + 1'b1;
end

//----------------------- data channel --------------------------
// data chahnnel control signal
//! reg [3:0] dcnt_start;   // decide which data_ctrl module work
//! always @(posedge clk or negedge rst_n) begin
//!    if(~rst_n)
//!       dcnt_start <= 4'h0;
//!    else if(trans_start)
//!       case(cmd_cnt)
//!          2'b00: dcnt_start[0] <= 1'b1;
//!          2'b01: dcnt_start[1] <= 1'b1;
//!          2'b10: dcnt_start[2] <= 1'b1;
//!          2'b11: dcnt_start[3] <= 1'b1;
//!          default: dcnt_start <= 4'h0;
//!       endcase
//!    else 
//!       dcnt_start <= 4'h0;
//! end
wire [3:0] dcnt_start;
assign dcnt_start = trans_req ? ( (cmd_cnt == 2'b00) ? 4'h1 :
                                    (cmd_cnt == 2'b01) ? 4'h2 :
                                    (cmd_cnt == 2'b10) ? 4'h4 :
                                    (cmd_cnt == 2'b11) ? 4'h8 : 4'h0 ) : 4'h0;


// TBD: cnt_max need accurate modify for delay time
always @(posedge clk or negedge rst_n) begin
   if(~rst_n)
      cnt_max <= 'h0;
   else
      case(nxt_cmd_state)
         MRR,VRD: cnt_max <= RRL >> 2;
         NWR,VWR,BWR: cnt_max <= ((WL + 32'd20) >> 2) - 2; //(WL + 32'd20) >> 2;         // WL_latency = WL_reg + 20
         NRD,BRD: cnt_max <= ARL >> 2;            
         MRS,ZQCL,ZQCS,SETID,SELID: cnt_max <= 'h0;
      endcase
end

// output declaration of module delay_cnt
wire [3:0] data_cnt [0:CNT_NUM-1];
wire [CNT_NUM-1:0] wait_finish;         // delay_cnt is ready to finish
wire [CNT_NUM-1:0] data_finish;         // write data's pointer; when data_finish = 1, write data is done
reg  [CNT_NUM-1:0] wait_finish_latch;   // in case last state is too long, such as read situation

genvar i;
generate
   for(i=0;i<CNT_NUM;i=i+1)begin:gen_delay_cnt
      delay_cnt #(
         .CNT_LEN 	       (CNT_LEN  ))
      u_delay_cnt(
         .clk        	    (clk             ),
         .rst_n      	    (rst_n           ),
         .dcnt_start 	    (dcnt_start[i]   ),
         .wait_finish_latch (wait_finish_latch[i]   ),
         .bwr_req    	    (bwr_req_latch[i]       ),
         .bn         	    (bn                     ),
         .cnt_max    	    (cnt_max         ),
         .data_cnt   	    (data_cnt[i]      ),
         .wait_finish       (wait_finish[i]   ),
         .data_finish       (data_finish[i]   )
      );
   end
endgenerate

generate
   for(i=0;i<CNT_NUM;i=i+1) begin: gen_finish_latch
      always @(posedge clk or negedge rst_n) begin
         if(~rst_n) begin
            wait_finish_latch[i] <= 5'h0;
         end
         else if(wait_finish[i] && (data_state[2:0] != (i[2:0] + 1'b1))) begin
            wait_finish_latch[i] <= 1'b1;
         end else if(data_state[2:0] == (i[2:0] + 1'b1)) begin
            wait_finish_latch[i] <= 1'b0;
         end
      end
   end
endgenerate

generate
   for(i=0;i<CNT_NUM;i=i+1) begin: gen_state_latch
      always @(posedge clk or negedge rst_n) begin
         if(~rst_n)
            state_latch[i] <= 5'h0;
         else if(trans_req) begin
            if(cmd_cnt==i)
                state_latch[i] <= cmd_state;
         end
     end
     assign mrr_req_latch[i]     = ( state_latch[i]==MRR)? 1'b1 : 1'b0;
     assign nwait_req_latch[i]   = ( (state_latch[i]==MRS) || (state_latch[i]==ZQCL) || (state_latch[i]==ZQCS) || (state_latch[i]==SETID) || (state_latch[i]==SELID) )? 1'b1 : 1'b0;
     assign rd_req_latch[i]      = ( (state_latch[i]==NRD) || (state_latch[i]==VRD) )? 1'b1 : 1'b0;
     assign brd_req_latch[i]     = ( (state_latch[i]==BRD) )? 1'b1 : 1'b0;
     assign wr_req_latch[i]      = ( (state_latch[i]==NWR) || (state_latch[i]==VWR) || (state_latch[i]==BWR) || (state_latch[i]==RFW) )? 1'b1 : 1'b0;
     assign bwr_req_latch[i]     = ( (state_latch[i]==BWR) )? 1'b1 : 1'b0;
   end
endgenerate

// dq rdata cnt
always @(posedge clk or negedge rst_n) begin
   if(~rst_n)
      dq_rdata_cnt <= 2'h0;
   else if(dq_rdata_done)                 // TBD: whether other error situation, let cnt =0
         dq_rdata_cnt <= 2'h0;
   else if(data_state != nxt_data_state)  // occur data_state change
         dq_rdata_cnt <= 2'h0;
   else if(dq_rvalid)begin                                          
          dq_rdata_cnt <= dq_rdata_cnt + 1'b1;
   end
end

assign dq_rdata_done = (dq_rdata_cnt == DQ_RDATA_CNT_MAX-1);

always @(posedge clk or negedge rst_n) begin
   if(~rst_n)
      brd_cnt <= 4'h0;
   else if(brd_cnt_done)                  // TBD: whether other error situation, let cnt =0
      brd_cnt <= 4'h0;
   else if(data_state != nxt_data_state)  // occur data_state change
      brd_cnt <= 4'h0;
   else if(dq_rdata_done)
      brd_cnt <= brd_cnt + 1'b1;
end

assign brd_cnt_done = (brd_cnt == bn) && dq_rdata_done;

// data channel fsm
always @(posedge clk or negedge rst_n) begin
   if(~rst_n)
      data_state <= DATA_IDLE;
   else
      data_state <= nxt_data_state;
end

always @(*) begin
   case(data_state)
      DATA_IDLE: begin
         case(data_state_latch) 
            DATA_C3: begin 
               if(wait_finish[0] || wait_finish_latch[0])
                  nxt_data_state = DATA_C0;
               else
                  nxt_data_state = DATA_IDLE;
               end
            DATA_C0: begin
               if(wait_finish[1] || wait_finish_latch[1])
                  nxt_data_state = DATA_C1;
               else
                  nxt_data_state = DATA_IDLE;
            end
            DATA_C1: begin
               if(wait_finish[2] || wait_finish_latch[2])
                  nxt_data_state = DATA_C2;
               else
                  nxt_data_state = DATA_IDLE;
            end
            DATA_C2: begin
               if(wait_finish[3] || wait_finish_latch[3])
                  nxt_data_state = DATA_C3;
               else
                  nxt_data_state = DATA_IDLE;
            end
            default: nxt_data_state = DATA_IDLE;
         endcase
      end
      DATA_C0: begin
         if((data_finish[0] && wr_req_latch[0]) || (dconv_done_pre && mrr_req_latch[0]) || (dq_rdata_done && rd_req_latch[0]) || (brd_cnt_done && brd_req_latch[0]) || nwait_req_latch[0])  begin // TBD: read data need specical preocess: rdata success write to fifo, then state can back to IDLE
            if(wait_finish[1] || wait_finish_latch[1])          // if not these jump, there is 1T internal bwtween 2 data process                               // TBD: nwait_req_latch jump to next state,but data_finish will still count?
               nxt_data_state = DATA_C1;                             
            else
               nxt_data_state = DATA_IDLE;
         end else
            nxt_data_state = DATA_C0;
      end
      DATA_C1: begin
         if((data_finish[1] && wr_req_latch[1]) || (dconv_done_pre && mrr_req_latch[1])  || (dq_rdata_done && rd_req_latch[1]) || (brd_cnt_done && brd_req_latch[1]) || nwait_req_latch[1] ) begin
            if(wait_finish[2] || wait_finish_latch[2])
               nxt_data_state = DATA_C2;
            else
               nxt_data_state = DATA_IDLE;
         end else
            nxt_data_state = DATA_C1;
      end
      DATA_C2: begin
         if((data_finish[2] && wr_req_latch[2]) || (dconv_done_pre && mrr_req_latch[2])  || (dq_rdata_done && rd_req_latch[2]) || (brd_cnt_done && brd_req_latch[2]) || nwait_req_latch[2] ) begin
            if(wait_finish[3] || wait_finish_latch[3])
               nxt_data_state = DATA_C3;
            else
               nxt_data_state = DATA_IDLE;
         end else
            nxt_data_state = DATA_C2;
      end
      DATA_C3: begin
         if((data_finish[3] && wr_req_latch[3]) || (dconv_done_pre && mrr_req_latch[3])  || (dq_rdata_done && rd_req_latch[3])|| (brd_cnt_done && brd_req_latch[3]) || nwait_req_latch[3] ) begin
            if(wait_finish[0] || wait_finish_latch[0])
               nxt_data_state = DATA_C0;
            else
               nxt_data_state = DATA_IDLE;
         end else
            nxt_data_state = DATA_C3;
      end
      default: nxt_data_state = DATA_IDLE;
   endcase
end

always @(posedge clk or negedge rst_n) begin
   if(~rst_n)
      data_state_latch <= DATA_C3;   // only DATA_C3 can jump to DATA_C0
   else if(data_state != DATA_IDLE) begin
      data_state_latch <= data_state;
   end
end


//------------------------ fifo  ----------------------------------
// wfifo control
wire dqs_wvalid_pre;

assign wfifo_rden_pre =  ( (nxt_data_state==DATA_C0) && wr_req_latch[0]) ||
                     ( (nxt_data_state==DATA_C1) && wr_req_latch[1]) ||
                     ( (nxt_data_state==DATA_C2) && wr_req_latch[2]) ||
                     ( (nxt_data_state==DATA_C3) && wr_req_latch[3]);

dff_pipe #( .DWIDTH(1)) u_wfifo_rden ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(wfifo_rden_pre), .dout(wfifo_rden) );
dff_pipe #( .DWIDTH(1)) u_dq_valid ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(wfifo_rden), .dout(dq_wvalid) );
dff_pipe #( .DWIDTH(1)) u_dqs_valid_pre ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(dq_wvalid), .dout(dqs_wvalid_pre) );

assign dq_wdata = dq_wvalid ? wfifo_rdata[DATA_WIDTH-1:0] : 64'hffff_ffff_ffff_ffff;
assign dm_wdata = dq_wvalid ? wfifo_rdata[WFIFO_WIDTH-1:DATA_WIDTH] : 8'hff;

assign dqs_wdata[7:0] = dq_wvalid ? 8'haa : (dqs_wvalid_pre ? 8'hbf : 8'hff);
assign dqs_wvalid[7:0] = dq_wvalid ? 8'hff : (wfifo_rden ? (WPream? 8'h3 :8'h0 ) : (dqs_wvalid_pre ? 8'hc0 : 8'h00) );

// rfifo control
assign rfifo_wren_pre = ( (data_state==DATA_C0) && (rd_req_latch[0] || brd_req_latch[0]) ) ||
                        ( (data_state==DATA_C1) && (rd_req_latch[1] || brd_req_latch[1]) ) ||
                        ( (data_state==DATA_C2) && (rd_req_latch[2] || brd_req_latch[2]) ) ||
                        ( (data_state==DATA_C3) && (rd_req_latch[3] || brd_req_latch[3]) );         // rfifo wren neccessary condition
assign rfifo_wren = dconv_valid ? 1'b1: (dq_rvalid ? ( rfifo_wren_pre ? 1'b1: 1'b0) : 1'b0 );  // IDLE: all cnt don't counter to DATA phase, ignore this rdata
assign rfifo_wdata = dconv_valid ? {16'h0,dconv_data} : (dq_rvalid ? ( rfifo_wren ? dq_rdata: 64'h0) : 64'h0);

dff_pipe #( .DWIDTH(1)) u_rfifo_rvalid ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(rfifo_rden), .dout(rfifo_rvalid) );

// r_reg fifo control
assign r_reg_fifo_wren_pre = ( (data_state==DATA_C0) && mrr_req_latch[0]) ||
                             ( (data_state==DATA_C1) && mrr_req_latch[1]) ||
                             ( (data_state==DATA_C2) && mrr_req_latch[2]) ||
                             ( (data_state==DATA_C3) && mrr_req_latch[3]);
assign r_reg_fifo_wren = dq_rvalid ? ( r_reg_fifo_wren_pre ? 1'b1: 1'b0) : 1'b0;
assign r_reg_fifo_wdata = dq_rvalid ? ( r_reg_fifo_wren ? dq_rdata: 64'h0) : 64'h0;

wire [10 : 0] rd_wrdata_count;
wire [10 : 0] wr_wrdata_count;
wire [10 : 0] rd_rddata_count;
wire [10 : 0] wr_rddata_count;

async_fifo_64bit_2048 u_wfifo (
  .wr_clk(axi_clk),                // input wire wr_clk
  .wr_rst(~axi_rstn | wfifo_flush),                // input wire wr_rst
  .rd_clk(clk),                // input wire rd_clk
  .rd_rst(~rst_n | wfifo_flush),                // input wire rd_rst
  .din(pcm_wr_data),                      // input wire [63 : 0] din
  .wr_en(pcm_wr_data_vld),                  // input wire wr_en
  .rd_en(wfifo_rden),                  // input wire rd_en
  .dout(wfifo_rdata),                    // output wire [63 : 0] dout
  .full(),                    // output wire full
  .almost_full(wfifo_full),      // output wire almost_full
  .empty(wfifo_empty),                  // output wire empty
  .rd_data_count(rd_wrdata_count),  // output wire [10 : 0] rd_data_count
  .wr_data_count(wr_wrdata_count)  // output wire [10 : 0] wr_data_count
);


// rfifo instance , output pipe
async_fifo_64bit_2048 u_rfifo (
  .wr_clk(clk),                // input wire wr_clk
  .wr_rst(~rst_n | rfifo_flush),                // input wire wr_rst
  .rd_clk(axi_clk),                // input wire rd_clk
  .rd_rst(~axi_rstn | rfifo_flush),                // input wire rd_rst
  .din(rfifo_wdata),                      // input wire [63 : 0] din
  .wr_en(rfifo_wren),                  // input wire wr_en
  .rd_en(rfifo_rden),                  // input wire rd_en
  .dout(rfifo_rdata),                    // output wire [63 : 0] dout
  .full(),                    // output wire full
  .almost_full(rfifo_full),      // output wire almost_full
  .empty(rfifo_empty),                  // output wire empty
  .rd_data_count(rd_rddata_count),  // output wire [10 : 0] rd_data_count
  .wr_data_count(wr_rddata_count)  // output wire [10 : 0] wr_data_count
);

dff_pipe #( .DWIDTH(1)) u_rvalid ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(~rfifo_empty), .dout(rvalid) );

// r_reg_fifo instance
sync_fifo #(
   .DATA_WIDTH 	(DATA_WIDTH         ),
   .DEPTH      	(8                  ))
u_r_reg_fifo(
   .clk   	      (clk                ),
   .rst_n 	      (rst_n              ),
   .wr_en 	      (r_reg_fifo_wren    ),
   .rd_en 	      (r_reg_fifo_rden    ),
   .wdata 	      (r_reg_fifo_wdata   ),
   .rdata 	      (r_reg_fifo_rdata   ),
   .full  	      (r_reg_fifo_full    ),
   .empty 	      (r_reg_fifo_empty   )
);

assign r_reg_fifo_rden = ~r_reg_fifo_empty;

// data convert instance
data_convert u_data_convert(
   .clk         	(clk               ),
   .rst_n       	(rst_n             ),
   .rfifo_empty 	(r_reg_fifo_empty  ),
   .rfifo_rden  	(r_reg_fifo_rden   ),
   .rfifo_rdata 	(r_reg_fifo_rdata  ),
   .format      	(data_format       ),
   .format_err  	(format_err        ),
   .o_data      	(dconv_data        ),
   .o_valid     	(dconv_valid       ),
   .o_done_pre    (dconv_done_pre    )
);

//------------------------ cmd_ack ----------------------------------
always @(posedge clk or negedge rst_n) begin
   if(~rst_n)
      cmd_ack <= 1'b0;
   else if((data_state != nxt_data_state) && (data_state != DATA_IDLE))
      cmd_ack <= 1'b1;
   else
      cmd_ack <= 1'b0;
end

endmodule 