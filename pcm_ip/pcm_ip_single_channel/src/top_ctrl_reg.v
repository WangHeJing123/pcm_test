// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-05-14
// version: 1.0
// description: backup part register in PCM
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-05-14  | first version          
// --------------------------------------------------------------------------

module top_ctrl_reg(
    input               clk                 ,
    input               rst_n               ,

    input               mrr_req             ,
    input               mrs_req             ,

    // MRS input
    input [28:0]        mrr_addr            ,
    input [28:0]        mrs_addr            ,
    input [15:0]        wdata               ,

    // MRR read data
    input       [63:0]  rdata               ,
    input               rvalid              ,

    //---- register output
    //  MR0
    output reg  [8:0]   RRL                 ,
    //  MR1
    output reg  [3:0]   Rtt_nom             , // Rtt(nom)
    output reg  [1:0]   ODI                 , // output driver impedance
    output reg  [8:0]   ARL                 ,
    //  MR2
    output reg  [3:0]   Rtt_wr              ,
    output reg  [3:0]   WL                  ,
    output reg          DataFormat          ,
    // MR4
    output reg          WPream              ,
    output reg          RPream              ,
    // MR5
    output reg  [3:0]   Rtt_park            ,
    // MR7
    output reg  [15:0]  training_pattern    ,
    // MR13
    output reg          ZQ_CAL_DONE         ,
    // MR14 + MR15 
    output reg  [35:0]  DEVICE_ID           ,
    // MR16
    output reg          DDR_SEL
);

    reg                 mrr_req_latch       ;
    wire        [17:0]  MRS_SEL             ; // MR_SEL[i] means MR[i] is selected
    wire        [17:0]  MRR_SEL             ;
    reg         [17:0]  MRR_SEL_latch       ; // latch MR_SEL for MRR command

//--------------------------------------------------------------------------
genvar i;
generate
    for (i=0; i<18; i=i+1) begin:MR_SEL_gen
        assign MRS_SEL[i] = ( mrs_addr[i] == 1'b1);
        assign MRR_SEL[i] = ( mrr_addr[i] == 1'b1);

        always @(posedge clk or negedge rst_n) begin
            if(~rst_n) 
                MRR_SEL_latch[i] <= 18'b0;
            else if (mrr_req)
                MRR_SEL_latch[i] <= MRR_SEL[i];
            else if(rvalid)
                MRR_SEL_latch[i] <= 18'b0;
        end
    end
endgenerate

always @(posedge clk or negedge rst_n) begin
    if(~rst_n)
        mrr_req_latch <= 1'b0;
    else if (mrr_req)
        mrr_req_latch <= 1'b1;
    else if(rvalid)
        mrr_req_latch <= 1'b0;
end
//----------------------------------------------------------------------------
//----------------------------- MR0 register ---------------------------------
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        RRL <= 9'd50;           //TBD
    end
   //! else if (mrs_req && MRS_SEL[0]) begin
   //!     RRL <= wdata[12:4];
   //! end
   //! else if (mrr_req_latch && MRR_SEL_latch[0] && rvalid ) begin
   //!     RRL <= rdata[12:4];
   //! end
end
//----------------------------------------------------------------------------
//----------------------------- MR1 register ---------------------------------
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        Rtt_nom <= 3'd0;
        ODI <= 2'b0;
        ARL <= 9'd107;           //TBD
    end
    else if (mrs_req && MRS_SEL[1]) begin
        Rtt_nom <= wdata[14:12];
        ODI <= wdata[11:10];
    //    ARL <= wdata[9:1];
    end
    else if (mrr_req_latch && MRR_SEL_latch[1] && rvalid ) begin
        Rtt_nom <= rdata[14:12];
        ODI <= rdata[11:10];
    //    ARL <= rdata[9:1];
    end
end
//----------------------------------------------------------------------------
//----------------------------- MR2 register ---------------------------------
// register meaning:
// Rtt_wr:  3'b000:  Dynamic ODT off
//          3'b001:  RZQ/2
//          3'b010:  RZQ/1
//          3'b011:  Hi-Z
//          3'b100:  RZQ/3
//          others:  Reserved         
// WL    :  WL_latency = WL_reg + 'd20  
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        Rtt_wr <= 3'd0;
        WL <= 4'h0;
        DataFormat <= 1'b1;
    end
    else if (mrs_req && MRS_SEL[2]) begin
        Rtt_wr <= wdata[9:7];
        WL <= wdata[6:3];
        DataFormat <= wdata[1];
    end
    else if (mrr_req_latch && MRR_SEL_latch[2] && rvalid ) begin
        Rtt_wr <= rdata[9:7];
        //WL <= rdata[6:3];
        DataFormat <= rdata[1];
    end
end
//----------------------------------------------------------------------------
//----------------------------- MR4 register ---------------------------------
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        WPream <= 1'b0;           //TBD
        RPream <= 1'b1;
    end
    else if (mrs_req && MRS_SEL[4]) begin
        WPream <= wdata[2];
        RPream <= wdata[1];
    end
    else if (mrr_req_latch && MRR_SEL_latch[4] && rvalid ) begin
        WPream <= rdata[2];
        RPream <= rdata[1];
    end
end
//----------------------------------------------------------------------------
//----------------------------- MR5 register ---------------------------------
// register meaning:
// Rtt_park:  3'b000:  Rtt_park disable
//            3'b001:  RZQ/4
//            3'b010:  RZQ/2
//            3'b011:  RZQ/6
//            3'b100:  RZQ/1
//            3'b101:  RZQ/5
//            3'b110:  RZQ/3
//            3'b111:  RZQ/7
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        Rtt_park <= 3'd0;           //TBD
    end
    else if (mrs_req && MRS_SEL[5]) begin
        Rtt_park <= wdata[15:13];
    end
    else if (mrr_req_latch && MRR_SEL_latch[5] && rvalid ) begin
        Rtt_park <= rdata[15:13];
    end
end
//----------------------------------------------------------------------------
//----------------------------- MR7 register ---------------------------------
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        training_pattern <= 16'h0;
    end
    else if (mrs_req && MRS_SEL[7]) begin
        training_pattern <= wdata[15:0];
    end
    else if (mrr_req_latch && MRR_SEL_latch[7] && rvalid ) begin
        training_pattern <= rdata[15:0];
    end
end
//----------------------------------------------------------------------------
//----------------------------- MR13 register ---------------------------------
// register meaning:
// ZQ_CAL_DONE:  after ZQCL/ZQCS cmd; less than 30 tck: ZQ_CAL_DONE = 0, meaning mem correctly receive ZQCL/ZQCS command
//                                    more than 1000 tck: ZQ_CAL_DONE = 1, meaning ZQCL/ZQCS commond done
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        ZQ_CAL_DONE <= 1'b1;           //TBD
    end
    else if (mrs_req && MRS_SEL[13]) begin
        ZQ_CAL_DONE <= wdata[14];
    end
    else if (mrr_req_latch && MRR_SEL_latch[13] && rvalid ) begin
        ZQ_CAL_DONE <= rdata[14];
    end
end
//----------------------------------------------------------------------------
//----------------------------- MR14 register ---------------------------------
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        DEVICE_ID[15:0] <= 16'h0;
    end
    else if (mrr_req_latch && MRR_SEL_latch[14] && rvalid ) begin
        DEVICE_ID[15:0] <= rdata[15:0];
    end
end
//----------------------------------------------------------------------------
//----------------------------- MR15 register ---------------------------------
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        DEVICE_ID[31:16] <= 16'h0;
    end
    else if (mrr_req_latch && MRR_SEL_latch[15] && rvalid ) begin
        DEVICE_ID[31:16] <= rdata[15:0];
    end
end
//----------------------------------------------------------------------------
//----------------------------- MR16 register ---------------------------------
always @(posedge clk or negedge rst_n) begin
    if(~rst_n) begin
        DDR_SEL <= 1'b0;            // TBD
        DEVICE_ID[35:32] <= 4'h0;
    end
    else if (mrs_req && MRS_SEL[16]) begin
        DDR_SEL          <= wdata[4];
    end
    else if (mrr_req_latch && MRR_SEL_latch[16] && rvalid ) begin
        DDR_SEL          <= rdata[4];
        DEVICE_ID[35:32] <= rdata[3:0];         //RO
    end
end


endmodule