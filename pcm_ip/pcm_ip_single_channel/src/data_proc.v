// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-05-08
// version: 1.0
// description: 
//          switch between SDR and DDR: dq_w/rdata and DQ_in/out
//          other swicth data to DQS_t/c
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-05-08  | first version   
// 2.0      | 2025-05-13  | restruct whole mode, add input width to 8x DQ; use io serdese replace ioddr
// 3.0      | 2025-06-04  | modify SERDESE to 4:1, add input to connect wr and training model at same time
// 3.5      | 2025-06-17  | modify data ratio to 8:1, add BITSLIP function
// 3.6      | 2025-06-24  | modify BITSLIP function
// --------------------------------------------------------------------------
/* @wavedrom data_proc with IOSERDESE2
{signal: [
  {name: 'dq_wdata',           wave: '45=.',data:['ABCDEFGH','IJKLMNOP'],period:8},
  {name: 'dqs_wdata[3:0',      wave: '=======.',data:['f','e','a','a','a','a','f'],period:4},
  {name: 'dq_valid',           wave: '1.0.',period:8},
  {},
  ['DQ',
  {name: 'D1',                  wave: '45x.',data:['A','I'],period:8},
  {name: 'D2',                  wave: '==x.',data:['B','J'],period:8},
  {name: 'D3',                  wave: '==x.',data:['C','K'],period:8},
  {name: 'D4',                  wave: '==x.',data:['D','L'],period:8},
  {name: 'D5',                  wave: '==x.',data:['E','M'],period:8},
  {name: 'D6',                  wave: '==x.',data:['F','N'],period:8},
  {name: 'D7',                  wave: '==x.',data:['G','O'],period:8},
  {name: 'D8',                  wave: '==x.',data:['H','P'],period:8},
  {name: 'CLK_DIV4',            wave: 'P...',period:8},
  {name: 'CLK',	                wave: 'P...............',period:2},
  {name: 'OQ',                  wave: 'x...............4=======5=======x...',data:['A','B','C','D','E','F','G','H','I','J','K','L','M','N','O','P'],period:1},
  {name: 'DQ_OE',               wave: '1...............0...............1...',period:1},
  ],
  ['DQS_c',
  {name: 'D1',                  wave: '========',data:['1','1','0','0','0','0','0','1'],period:4},
  {name: 'D2',                  wave: '========',data:['1','1','1','1','1','1','1','1'],period:4},
  {name: 'D3',                  wave: '========',data:['1','0','0','0','0','0','1','1'],period:4},
  {name: 'D4',                  wave: '========',data:['1','0','1','1','1','1','1','1'],period:4},
  {name: 'CLK_DIV2',            wave: 'P........',period:4},
  {name: 'CLK',		            wave: 'P.................',period:2},
  {name: 'T1',                  wave: '=.=....=.',data:['1','0','1'],period:4},
  {name: 'OQS_c',               wave: '1...........0..10101010101010101....',period:1},
  {name: 'DQS_OE',              wave: '1...........0...................1...',period:1},
  ],
  {name: 'OQS_t',               wave: '1..............010101010101010101...',period:1},
],}
*/
// data_proc.v
// don't support 8/10 tck mode during read when dll-off 
module data_proc#(
    parameter       DATA_WIDTH  = 64            ,
    parameter       DQS_WIDTH   = DATA_WIDTH/8
)(
    input                       clk             ,                  // sys clk
    input                       rst_n           ,

    input                       WPream          ,    // Write preamble, 0: 1tck; 1: 2tck    = MR4.[A2]
    input                       RPream          ,    // Read preamble,  0: 1tck; 1: 2tck    = MR4.[A1]

    input                       trans_mux       ,

    input      [DATA_WIDTH-1:0] dq_wdata_train  ,
    input      [DATA_WIDTH-1:0] dq_wdata_wr     ,
    input                       dq_wvalid_train ,
    input                       dq_wvalid_wr    ,

    input      [DQS_WIDTH-1:0]  dqs_wdata_train ,          
    input      [DQS_WIDTH-1:0]  dqs_wdata_wr    ,
    input      [DQS_WIDTH-1:0]  dqs_wvalid_train,
    input      [DQS_WIDTH-1:0]  dqs_wvalid_wr   ,

    output     [DATA_WIDTH-1:0] dq_wdata        ,
    output                      dq_wdata_oe     ,
    output     [DQS_WIDTH-1:0]  dqs_wdata       ,
    output     [DQS_WIDTH-1:0]  dqs_wdata_oe    ,

    // receive data proc
    input      [DATA_WIDTH-1:0] rd_dq_phy       ,   // data from phy
    input      [DQS_WIDTH-1:0]  rd_dqs_phy      ,
    output     [DATA_WIDTH-1:0] dq_rdata        ,
    output                      dq_rvalid
);

//----------------------------------- DQ/DQS output process ------------------------------------
// mux
wire dq_wvalid;
wire [7:0] dqs_wvalid;

assign dq_wdata   = trans_mux ? dq_wdata_train : dq_wdata_wr;
assign dq_wvalid  = trans_mux ? dq_wvalid_train : dq_wvalid_wr;
assign dqs_wdata  = trans_mux ? dqs_wdata_train : dqs_wdata_wr;
assign dqs_wvalid = trans_mux ? dqs_wvalid_train : dqs_wvalid_wr;

assign dq_wdata_oe = ~dq_wvalid;
assign dqs_wdata_oe = ~dqs_wvalid;

//----------------------------------- DQ/DQS input process -----------------------------------
// bitslip function     
wire [DATA_WIDTH-1:0]    dq_data_latch                  ;
reg  [DATA_WIDTH-1:0]    dq_rdata_shift     [7:0]       ;
wire [DATA_WIDTH-1:0]    dq_rdata_bitslip               ;
wire [DQS_WIDTH-1:0]     dqs_data_latch                 ;
reg  [DQS_WIDTH-1:0]     dqs_rdata_shift    [7:0]       ;
reg  [DQS_WIDTH-1:0]     dqs_rdata_bitslip              ;
wire [DQS_WIDTH-1:0]     dqs_init;

reg  [3:0]               shift_cnt;
reg  [1:0]               dq_rvalid_cnt;      // dq_rvalid must 4/8/16....
reg                      dq_rvalid_pre;

assign dqs_init = RPream ? 8'he : 8'h2;

dff_pipe #( .DWIDTH(DATA_WIDTH)) u_dq_latch  ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(rd_dq_phy),  .dout(dq_data_latch) );
dff_pipe #( .DWIDTH(DQS_WIDTH )) u_dqs_latch ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(rd_dqs_phy), .dout(dqs_data_latch) );

wire [DQS_WIDTH-1:0]     low_mask,high_mask             ;
assign low_mask = {(8'd1 << shift_cnt) - 1'b1};
assign high_mask = ~low_mask;

always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        dqs_rdata_bitslip <= 8'h0;
    end else if(shift_cnt == 3'h0)begin
        dqs_rdata_bitslip <= rd_dqs_phy;
    end else begin  
        dqs_rdata_bitslip <= { ((dqs_data_latch & low_mask   ) <<   (8-shift_cnt) ) | ((rd_dqs_phy & high_mask   )  >>   shift_cnt) };
    end
end
// note rtl: just for refreences
    //! wire [DATA_WIDTH-1:0]    low_mask_64,high_mask_64       ;
    //! wire [DQS_WIDTH-1:0]     low_mask,high_mask             ;
    //! assign low_mask = {(8'd1 << bitslip_dqs_cnt) - 1'b1};
    //! assign high_mask = ~low_mask;
    //! assign low_mask_64 = {(64'd1 << (8*bitslip_dq_cnt)) - 1'b1};
    //! assign high_mask_64 = ~low_mask_64;

    //! always @(posedge clk or negedge rst_n) begin
    //!     if(~rst_n) begin
    //!         dq_rdata_bitslip  <= 64'h0;
    //!     end else if(bitslip_dq_cnt == 3'h0)begin
    //!         dq_rdata_bitslip  <= rd_dq_phy;
    //!     end else begin  
    //!         dq_rdata_bitslip  <= { ((dq_data_latch  & low_mask_64) << 8*(8-bitslip_dq_cnt ) ) | ((rd_dq_phy  & high_mask_64)  >> 8*bitslip_dq_cnt ) };
    //!     end
    //! end

    //! always @(posedge clk or negedge rst_n) begin
    //!     if(~rst_n) begin
    //!         dqs_rdata_bitslip <= 8'h0;
    //!     end else if(bitslip_dqs_cnt == 3'h0)begin
    //!         dqs_rdata_bitslip <= rd_dqs_phy;
    //!     end else begin  
    //!         dqs_rdata_bitslip <= { ((dqs_data_latch & low_mask   ) <<   (8-bitslip_dqs_cnt) ) | ((rd_dqs_phy & high_mask   )  >>   bitslip_dqs_cnt) };
    //!     end
    //! end
integer i;

always @(posedge clk or negedge rst_n) begin
    if(~rst_n)
        for(i=0; i<8; i=i+1) begin
            dq_rdata_shift[i] <= 8'h0;
        end
    else begin
        dq_rdata_shift[0] <= rd_dq_phy;
        dq_rdata_shift[1] <= {dq_data_latch[ 7:0], rd_dq_phy[63:8 ] };
        dq_rdata_shift[2] <= {dq_data_latch[15:0], rd_dq_phy[63:16] };
        dq_rdata_shift[3] <= {dq_data_latch[23:0], rd_dq_phy[63:24] };
        dq_rdata_shift[4] <= {dq_data_latch[31:0], rd_dq_phy[63:32] };
        dq_rdata_shift[5] <= {dq_data_latch[39:0], rd_dq_phy[63:40] };
        dq_rdata_shift[6] <= {dq_data_latch[47:0], rd_dq_phy[63:48] };
        dq_rdata_shift[7] <= {dq_data_latch[55:0], rd_dq_phy[63:56] };
    end
end

always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        for(i=0; i<8; i=i+1) begin
            dqs_rdata_shift[i] <= 8'h0;
        end
    end else begin
        dqs_rdata_shift[0] <= rd_dqs_phy;
        dqs_rdata_shift[1] <= { dqs_data_latch[0  ], rd_dqs_phy[7:1] };
        dqs_rdata_shift[2] <= { dqs_data_latch[1:0], rd_dqs_phy[7:2] };
        dqs_rdata_shift[3] <= { dqs_data_latch[2:0], rd_dqs_phy[7:3] };
        dqs_rdata_shift[4] <= { dqs_data_latch[3:0], rd_dqs_phy[7:4] };
        dqs_rdata_shift[5] <= { dqs_data_latch[4:0], rd_dqs_phy[7:5] };
        dqs_rdata_shift[6] <= { dqs_data_latch[5:0], rd_dqs_phy[7:6] };
        dqs_rdata_shift[7] <= { dqs_data_latch[6:0], rd_dqs_phy[7]   };
    end
end

always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        shift_cnt <= 4'h0;
        dq_rvalid_pre <= 1'b0;
    end else if((dqs_rdata_shift[0] == dqs_init)) begin
        shift_cnt <= 4'h0;
        dq_rvalid_pre <= 1'b1;
    end else if((dqs_rdata_shift[1] == dqs_init)) begin
        shift_cnt <= 4'h1;
        dq_rvalid_pre <= 1'b1;
    end else if((dqs_rdata_shift[2] == dqs_init)) begin
        shift_cnt <= 4'h2;
        dq_rvalid_pre <= 1'b1;
    end else if((dqs_rdata_shift[3] == dqs_init)) begin
        shift_cnt <= 4'h3;
        dq_rvalid_pre <= 1'b1;
    end else if((dqs_rdata_shift[4] == dqs_init)) begin
        shift_cnt <= 4'h4;
        dq_rvalid_pre <= 1'b1;
    end else if((dqs_rdata_shift[5] == dqs_init)) begin
        shift_cnt <= 4'h5;
        dq_rvalid_pre <= 1'b1;
    end else if((dqs_rdata_shift[6] == dqs_init)) begin
        shift_cnt <= 4'h6;
        dq_rvalid_pre <= 1'b1;
    end else if((dqs_rdata_shift[7] == dqs_init)) begin
        shift_cnt <= 4'h7;
        dq_rvalid_pre <= 1'b1;
    end else if((rd_dqs_phy == 8'h0) && (dq_rvalid_cnt==2'h3)) begin    //totoal DQS length is 8*8+1 tck, so dqs_phy length must be 9; therefore after last data, dqs_phy will be 0
        dq_rvalid_pre <= 1'b0;
    end
end

always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        dq_rvalid_cnt <= 2'h0;
    end else if(dq_rvalid_pre)begin
        dq_rvalid_cnt <= dq_rvalid_cnt + 1'b1; 
    end else begin
        dq_rvalid_cnt <= 2'h0;
    end
end


// can add DFF to improve timing
assign dq_rdata_bitslip = (shift_cnt == 4'h0) ? dq_rdata_shift[0] :
                  (shift_cnt == 4'h1) ? dq_rdata_shift[1] :
                  (shift_cnt == 4'h2) ? dq_rdata_shift[2] :
                  (shift_cnt == 4'h3) ? dq_rdata_shift[3] :
                  (shift_cnt == 4'h4) ? dq_rdata_shift[4] :
                  (shift_cnt == 4'h5) ? dq_rdata_shift[5] :
                  (shift_cnt == 4'h6) ? dq_rdata_shift[6] :
                  (shift_cnt == 4'h7) ? dq_rdata_shift[7] : dq_rdata_shift[0];

//dff_pipe #( .DWIDTH(1)) u_dq_rvalid  ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(dq_rvalid_pre),  .dout(dq_rvalid) );
assign dq_rvalid = dq_rvalid_pre;

// TBD: DMI/DB function

assign dq_rdata = dq_rdata_bitslip;
//assign dq_rvalid = (dqs_rdata == 8'haa);


endmodule