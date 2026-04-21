// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-04-30
// version: 1.0
// description: convert register rdata format: from 32byte to 2byte; return check result
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-04-30  | first version   
// 2.0      | 2025-05-14  | modify input data width from 16 -> 64
// 3.0      | 2025-08-29  | fix bug: serial/parallel decode
// --------------------------------------------------------------------------

/* @wavedrom basic waveform
{signal: [
  {name: 'CK', wave: 'p.................',period:1},
  ['extentral',
    {name: 'rfifo_wren',      wave: '01....|01....|0...',data: ['','v',''],period:1},
    {name: 'rfifo_wdata',     wave: '=87===|x87==|=....',data: ['','d0','d1',''],period:1},
    {name: 'rfifo_empty',     wave: '1.0...|.10....1...',data: ['','v',''],period:1},
    {name: 'rfifo_rden',      wave: '0.1...|.01....0...',data: ['','v',''],period:1},
  ],
  {},
  ['port',
    {name: 'rfifo_rdata',     wave: '=..87=|=4x87=|4=..',data: ['','d0','d1',''],period:1},
    {name: 'o_data',          wave: '=...==|==5=.==|=5=',data: ['','',''],period:1},
    {name: 'o_valid',         wave: '0.....|..10...|.10',data: [],period:1},
    {name: 'frame_err',       wave: '0.....|..1.0..|...',data: [],period:1},
  ],
    {name: 'cnt',             wave: '=...==|===.==|===.',data: ['0','1','','','f','0','1','','','f','0'],period:1},
   {},
    {name: 'frame_err_pre',   wave: '0.....|.10...|....',data: [],period:1},
],}
*/

module data_convert
(
    input                   clk         ,
    input                   rst_n       ,
    input                   rfifo_empty ,
    input                   rfifo_rden  ,
    input   [63:0]          rfifo_rdata ,
    input                   format      , // select serial or parallel; 0: serial; 1: parallel

    output reg              format_err  , // format error information
    output reg [15:0]       o_data      , // data after convert
    output reg              o_valid     ,
    output                  o_done_pre    // use to control data fsm switch
);
    
    reg                     format_err_pre,format_err_pre1;
    reg        [3:0]        cnt         ; // internal counter
    wire                    cnt_en      ;

dff_pipe #( .DWIDTH(1)) u_cnt_en ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(rfifo_rden), .dout(cnt_en) );

always @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
       cnt <= 4'h0;
    end else if (cnt_en) begin
        if(cnt == 4'h3)
            cnt <= 4'h0;
        else
            cnt <= cnt + 4'h1;
    end else begin
       cnt <= 4'h0;
    end
end

// o_done_pre: let data_state finish, ensure r_ref_fifo wlen is 4 one rdata
assign o_done_pre = (cnt==4'h1);    // these time conv data write to fifo  
integer i;
always @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
       o_data <= 16'h0;
    end else if (cnt_en) begin
        if(~format)begin  // serial format
            case(cnt)
                4'h0: o_data[7:0]  <= {rfifo_rdata[0],rfifo_rdata[8],rfifo_rdata[16],rfifo_rdata[24],rfifo_rdata[32],rfifo_rdata[40],rfifo_rdata[48],rfifo_rdata[56]};
                4'h1: o_data[15:8] <= {rfifo_rdata[0],rfifo_rdata[8],rfifo_rdata[16],rfifo_rdata[24],rfifo_rdata[32],rfifo_rdata[40],rfifo_rdata[48],rfifo_rdata[56]};  
            endcase
        end 
        else begin      // parallel format
            case(cnt)
                4'h0: o_data[15:0] <= {rfifo_rdata[7:0],rfifo_rdata[15:8]};
            endcase
        end
    end else 
       o_data <= 16'h0;   
end

always @(*) begin
    if (cnt_en) begin
        if(~format)begin  // serial format
            case(cnt)
                4'h0,4'h1: format_err_pre1 <= 1'b0;
                4'h2: format_err_pre1 <= ( o_data[7:0]  != {rfifo_rdata[0],rfifo_rdata[8],rfifo_rdata[16],rfifo_rdata[24],rfifo_rdata[32],rfifo_rdata[40],rfifo_rdata[48],rfifo_rdata[56]} ); // monitor 8~15 cycle data whether qual to 0~7 cycle data
                4'h3: format_err_pre1 <= ( o_data[15:8] != {rfifo_rdata[0],rfifo_rdata[8],rfifo_rdata[16],rfifo_rdata[24],rfifo_rdata[32],rfifo_rdata[40],rfifo_rdata[48],rfifo_rdata[56]} );
            endcase   
            format_err_pre <= ( {rfifo_rdata[2],rfifo_rdata[4],rfifo_rdata[6],rfifo_rdata[8],rfifo_rdata[10],rfifo_rdata[12],rfifo_rdata[14]}     == {7{rfifo_rdata[0]}} ) ||
                              ( {rfifo_rdata[18],rfifo_rdata[20],rfifo_rdata[22],rfifo_rdata[24],rfifo_rdata[26],rfifo_rdata[28],rfifo_rdata[30]} == {7{rfifo_rdata[16]}} ) ||
                              ( {rfifo_rdata[34],rfifo_rdata[36],rfifo_rdata[38],rfifo_rdata[40],rfifo_rdata[42],rfifo_rdata[44],rfifo_rdata[46]} == {7{rfifo_rdata[32]}} ) ||
                              ( {rfifo_rdata[50],rfifo_rdata[52],rfifo_rdata[54],rfifo_rdata[56],rfifo_rdata[58],rfifo_rdata[60],rfifo_rdata[62]} == {7{rfifo_rdata[48]}} ) ||
                              ( {rfifo_rdata[3],rfifo_rdata[5],rfifo_rdata[7],rfifo_rdata[9],rfifo_rdata[11],rfifo_rdata[13],rfifo_rdata[15]}     == {7{rfifo_rdata[1]}} ) ||
                              ( {rfifo_rdata[19],rfifo_rdata[21],rfifo_rdata[23],rfifo_rdata[25],rfifo_rdata[27],rfifo_rdata[29],rfifo_rdata[31]} == {7{rfifo_rdata[17]}} ) ||
                              ( {rfifo_rdata[35],rfifo_rdata[37],rfifo_rdata[39],rfifo_rdata[41],rfifo_rdata[43],rfifo_rdata[45],rfifo_rdata[47]} == {7{rfifo_rdata[33]}} ) ||
                              ( {rfifo_rdata[51],rfifo_rdata[53],rfifo_rdata[55],rfifo_rdata[57],rfifo_rdata[59],rfifo_rdata[61],rfifo_rdata[63]} == {7{rfifo_rdata[49]}} ) ||
                              ( rfifo_rdata[0]  == ~rfifo_rdata[1]  ) || 
                              ( rfifo_rdata[16] == ~rfifo_rdata[17] ) ||
                              ( rfifo_rdata[32] == ~rfifo_rdata[33] ) || 
                              ( rfifo_rdata[48] == ~rfifo_rdata[49] ) ;                                      // check one cycle data whether correct
        end 
        else begin      // parallel format
            case(cnt)
                4'h0: format_err_pre <= ({3{rfifo_rdata[15:0]}} != rfifo_rdata[63:16]);
                4'h1,4'h2,4'h3: begin
                    format_err_pre <= ( {4{o_data[15:0]}}  != rfifo_rdata[63:0] );
                end
            endcase
        end
    end else begin
        format_err_pre1 <= 1'b0;
        format_err_pre  <= 1'b0;
    end 
end

always @(posedge clk or negedge rst_n) begin
    if (~rst_n)
        format_err <= 1'b0;
    else if( cnt_en && (format_err_pre || (format_err_pre1 && ~format)) )           // set frame_err only when cnt enable, in case format_err init value
        format_err <= 1'b1;
    else if(o_valid && ~format_err_pre && (~format_err_pre1 || format) )            // clear frame_err after one valid data length
        format_err <= 1'b0;
    else if (~cnt_en)
        format_err <= 1'b0;
end

always @(posedge clk or negedge rst_n) begin
    if (~rst_n)
        o_valid <= 1'b0;
    else if (cnt_en && (cnt==4'h3) )
        o_valid <= 1'b1;
    else 
        o_valid <= 1'b0;
end

endmodule