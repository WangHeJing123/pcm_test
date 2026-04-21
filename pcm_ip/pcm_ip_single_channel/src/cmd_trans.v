// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-04-18
// version: 1.0
// description: use to transform cmd 
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-04-18  | first version
// 2.0      | 2025-05-14  | add oserdese to increase output frequecy
// --------------------------------------------------------------------------
/*@wavedrom cmd_trans module timing
{signal: [
  {name: 'CK',           wave: 'p...................',period:1},
  {name: 'CK_DIV2',      wave: 'p.........',period:2},
  {},
  {name: 'xx_req',       wave: '010.......',period:2},
  {name: 'CA_OSERDESE',  wave: 'x.3456x...',data:[''],period:2},
  {name: 'CSn_OSERDESE', wave: '=.=====...',data:['f','0','0','0','0','f'],period:2},
  ['handshake',
   	{name: 'tran_req',   wave: '0.10......',period:2},
    {name: 'tran_start', wave: '0...10....',period:2},
   	{name: 'trans_done', wave: '0......10.',period:2},
    {name: 'cmd_cnt',    wave: '=..======.',data:['0','1','2','3','4','5','0'],period:2},
  ],
    {name: 'CA_out',     wave: 'x......3=4=5=6=x....',period:1},
    {name: 'CS_n',       wave: '1......0.......1....',period:1},
  {},
  ['CA_out format',
   {name: 'CK',    wave: 'p.........',period:2},
   {name: 'CA[0]', wave: 'x========x',data:['CMD','BA[0]',	 'ADDR[6]', 'ADDR[17]','BN[0]','ADDR[0]','ADDR[5]', 'UOP[0]','0'],period:2},
   {name: 'CA[1]', wave: 'x========x',data:['CMD','BA[1]',	 'ADDR[7]', 'ADDR[18]','BN[1]','ADDR[1]','ADDR[12]','UOP[1]','0'],period:2},
   {name: 'CA[2]', wave: 'x========x',data:['CMD','BA[2]',	 'ADDR[8]', 'ADDR[19]','BN[2]','ADDR[2]','ADDR[13]','UOP[2]','0'],period:2},
   {name: 'CA[3]', wave: 'x========x',data:['CMD','BA[3]',	 'ADDR[9]', 'ADDR[20]','BN[3]','ADDR[3]','ADDR[14]','UOP[3]','0'],period:2},
   {name: 'CA[4]', wave: 'x========x',data:['CMD','ADDR[24]','ADDR[10]','ADDR[21]','LA',   'ADDR[4]','ADDR[15]','UOP[4]','0'],period:2},
   {name: 'CA[5]', wave: 'x========x',data:['CMD','ADDR[23]','ADDR[11]','ADDR[22]','---',  'ADDR[16]','FW',     'UOP[5]','0'],period:2},
  ],
   {name: 'CS_n',  wave: '10.......1',period:2},
  ]}
*/

// combine interface
module cmd_trans(
    input                clk                ,                              // clk, slowest
    input                rst_n              ,
    
    input                trans_mux          ,
    // cmd convert signal
    input       [71:0]   CA_parallel_train  , 
    input       [71:0]   CA_parallel_wr     ,           
    input       [11:0]   CSn_parallel_train ,       // CS_n parallel input
    input       [11:0]   CSn_parallel_wr    ,
    
    // output to phy
    output reg  [23:0]   CA_OSERDESE_in     ,
    output reg  [ 3:0]   CSn_OSERDESE_in    ,

    // input output control signal
    input                trans_req_train    ,   
    input                trans_req_wr       ,
    output  reg          trans_start        ,          // OSERDESE first output
    output  reg          trans_valid        ,         // OSERDES is working
    output  reg          trans_done                   // pullup when OSERDESE tran 9th tCK: currnent max trans 9 tCK; need delay if time modify
);

    wire [71:0] CA_parallel;
    wire [11:0] CSn_parallel;
    wire        trans_req;

    assign CSn_parallel = trans_mux ? CSn_parallel_train : CSn_parallel_wr;
    assign CA_parallel  = trans_mux ? CA_parallel_train : CA_parallel_wr;
    assign trans_req    = trans_mux ? trans_req_train : trans_req_wr;

    // CA/CSn parallel latch
    reg [71:0] CA_parallel_latch;
    reg [11:0] CSn_parallel_latch;
    always @(posedge clk or negedge rst_n) begin
        if(~rst_n)begin
            CA_parallel_latch <= 72'h0;
            CSn_parallel_latch <= 12'h0;
        end else if (trans_req) begin
            CA_parallel_latch <= CA_parallel;
            CSn_parallel_latch <= CSn_parallel;
        end
    end


    reg [3:0] cmd_cnt;          // indicate where the current cmd trans
    always @(posedge clk or negedge rst_n) begin
        if(~rst_n)
            cmd_cnt <= 1'b0;
        else if(cmd_cnt == 4'h3) begin
            cmd_cnt <= 1'b0;
        end
        else if(trans_req || (cmd_cnt != 4'h0)) begin
            cmd_cnt <= cmd_cnt + 1'b1;
        end     
    end

    always @(posedge clk or negedge rst_n) begin
        if(~rst_n) begin
            trans_start <= 1'b0;
            trans_done <= 1'b0;
        end else if(cmd_cnt == 4'h2) begin      //TBD
            trans_start <= 1'b1;
            trans_done <= 1'b0;
        end else if(cmd_cnt == 4'h3) begin      //TBD
            trans_start <= 1'b0;
            trans_done <= 1'b1;
        end else begin
            trans_start <= 1'b0;
            trans_done <= 1'b0;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if(~rst_n) begin
            trans_valid <= 1'b0;
        end else if(trans_req) begin
            trans_valid <= 1'b1;
        end else if(trans_done)begin
            trans_valid <= 1'b0;
        end
    end

    // depend on config convert OSERDESE input data width
    always @(posedge clk or negedge rst_n) begin
        if(~rst_n) begin
            CA_OSERDESE_in <= 24'h0;
            CSn_OSERDESE_in <= 4'h0;
        end
        else if(trans_req)begin
            CA_OSERDESE_in <= CA_parallel[71:48];
            CSn_OSERDESE_in <= CSn_parallel[11:8];
        end
        else begin
            case(cmd_cnt)
            4'h1:begin
                CA_OSERDESE_in <= CA_parallel_latch[47:24];
                CSn_OSERDESE_in <= CSn_parallel_latch[7:4];
            end
            4'h2:begin
                CA_OSERDESE_in <= CA_parallel_latch[23:0];
                CSn_OSERDESE_in <= CSn_parallel_latch[3:0];
            end
            default:begin
                CA_OSERDESE_in <= 24'hff_ffff;
                CSn_OSERDESE_in <= 4'hf;
            end
            endcase
        end
    end



    

endmodule