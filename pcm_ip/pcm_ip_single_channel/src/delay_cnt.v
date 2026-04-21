// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-04-28
// version: 1.0
// description: counter one data channel delay
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-04-27  | first version     
// 2.0      | 2025-05-07  | add bwr_req process
// --------------------------------------------------------------------------
/* @wavedrom basic fucntion demo
{signal: [
  	{name: 'CK', 			  wave: 'p...|..|.....|...|....',period:1},
    {name: 'mrr_req',         wave: '010.|..|10...|...|....',period:1},
    {name: 'mode_start',      wave: '0.10...|.10..|...|....',period:1},
    {name: 'delay_cnt0',      wave: '=...==.|..===|==.|....',data: ['0','1','','RRL-1','0','','7','0'],period:1},
    {name: 'delay_cnt1',      wave: '=......|...==|===|==..',data: ['0','1','','RRL-1','0','','7','0'],period:1},
    {name: 'rfifo_wdata',     wave: '=......|.....|..5=|.6=',data: ['','',''],period:1}
],}
*/
module delay_cnt#(
    parameter CNT_LEN       = 32
)(
    input                   clk                 ,
    input                   rst_n               ,

    input                   dcnt_start          ,
    input   [CNT_LEN-1:0]   cnt_max             ,
    input                   wait_finish_latch   ,
    input                   bwr_req             , // special process for bwr
    input   [3:0]           bn                  ,

    output  [3:0]           data_cnt            , // confirm timing in write data
    output                  wait_finish         , // WAIT state last cnt
    output                  data_finish           // DATA state last cnt

);

//---------------------- signal declare -------------------------
// counter signal
reg [CNT_LEN-1:0] cnt;
reg [CNT_LEN-1:0] cnt_max_latch;

always @(posedge clk or negedge rst_n) begin
    if(~rst_n)
        cnt_max_latch <= 'h0;
    else if(dcnt_start)
        cnt_max_latch <= cnt_max;
    
end


// wr data ctrl fsm
reg [1:0] dcnt_state,nxt_dcnt_state;
parameter IDLE = 2'h0,
          WAIT = 2'h1,
          DATA = 2'h2;

always @(posedge clk or negedge rst_n) begin
    if(~rst_n)
        dcnt_state <= IDLE;
    else
        dcnt_state <= nxt_dcnt_state;
end

always @(*) begin
    case(dcnt_state)
        IDLE: begin
            if(dcnt_start)
                nxt_dcnt_state = WAIT;
            else
                nxt_dcnt_state = IDLE;
        end
        WAIT: begin
            if(cnt == cnt_max_latch)
                nxt_dcnt_state = DATA;
            else
                nxt_dcnt_state = WAIT;
        end
        DATA: begin
            if((~bwr_req && (cnt == 3'h2))|| (bwr_req && (cnt == ({bn[3:0],2'h2})) ))    //TBD: modify due to wait_finish_latch
                nxt_dcnt_state = IDLE;
            else
                nxt_dcnt_state = DATA;
        end
        default: nxt_dcnt_state = IDLE;
    endcase
end

always @(posedge clk or negedge rst_n) begin
    if(~rst_n)
        cnt <= 'h0;
    else if((dcnt_state==WAIT) || (dcnt_state==DATA) ) begin
        if(wait_finish)
            cnt <= 'h0; 
        else if(~wait_finish_latch)
            cnt <= cnt + 1'b1;
    end       
    else
        cnt <= 'h0;
end

assign wait_finish = (dcnt_state==WAIT) && (nxt_dcnt_state==DATA);
assign data_finish = (dcnt_state==DATA) && (nxt_dcnt_state==IDLE);
assign data_cnt = cnt[3:0];                                     //low 4bit is enough

endmodule