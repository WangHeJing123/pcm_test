// 2025-08-06: add rx_cmd_ready signal, incase new cmd come in when old cmd is not done
// 2025-08-19: modify comand format for axi interface
module pcm_main_ctrl #(
    parameter                           SYSCLK_FREQ = 10000000     ,     // 10M
    parameter                           DATA_WIDTH  = 64           ,
    parameter                           DQS_WIDTH   = DATA_WIDTH/8 ,
    parameter                           STRB_WIDTH  = 4            ,
    parameter                           tWL      = 20              ,
    parameter                           tRRL     = 9'd59           ,
    parameter                           tDLLK    = 3'b0            ,
    parameter                           tARL     = 9'd107          ,
    parameter                           tZQCL    = 912             
)(
    input                               clk                        ,
    input                               reset_n                    ,
    input                               axi_clk                    ,
    input                               axi_rstn                   ,
    input                               IDELAYCTRL_RDY             ,

  //---------------data process module--------------
    // AXI-Stream 0
    (* MARK_DEBUG="true" *)input              [  63:0]         axi_rx_tdata               ,
    (* MARK_DEBUG="true" *)input              [   7:0]         axi_rx_tkeep               ,
    (* MARK_DEBUG="true" *)input                               axi_rx_tlast               ,
    (* MARK_DEBUG="true" *)output                              axi_rx_tready              ,
    (* MARK_DEBUG="true" *)input                               axi_rx_tvalid              ,

    (* MARK_DEBUG="true" *)output             [  63:0]         axi_tx_tdata               ,
    (* MARK_DEBUG="true" *)output             [   7:0]         axi_tx_tkeep               ,
    (* MARK_DEBUG="true" *)output reg                          axi_tx_tlast               ,
    (* MARK_DEBUG="true" *)input                               axi_tx_tready              ,
    (* MARK_DEBUG="true" *)output reg                          axi_tx_tvalid              ,

    //user interface
    (* MARK_DEBUG="true" *)output             [  63:0]         pcm_wr_data                ,
    (* MARK_DEBUG="true" *)output                              pcm_wr_data_vld            ,
    (* MARK_DEBUG="true" *)input                               wfifo_full                 ,

    (* MARK_DEBUG="true" *)output                              rfifo_rden                 ,
    (* MARK_DEBUG="true" *)input              [  63:0]         rfifo_rdata                ,
    input                               rfifo_rvalid               ,
    (* MARK_DEBUG="true" *)input                               rfifo_empty                ,
  //command req
    input              [  28:0]         rx_addr                    ,
    input              [  28:0]         rx_len                     ,
    input              [   7:0]         rx_cmd                     ,
    input                               rx_cmd_vld                 ,//pulse
    output                              rx_cmd_ready               ,
    output                              ack_interrupt              ,
  // register control
    input                               fwr_en                     ,

  //--------------- pcm timing module--------------
  //write & read
    output reg                          mrs_req                    ,
    output reg         [  28:0]         mrs_addr                   ,
    output reg         [  15:0]         mrs_data                   ,
    output                              mrr_req                    ,
    output             [  28:0]         mrr_addr                   ,
    (* MARK_DEBUG="true" *)input                               trans_done                 ,
    output                              zqcl_req                   ,
    output reg                          setid_req                  ,
    output                              selid_req                  ,
    (* MARK_DEBUG="true" *)input                               cmd_ack                    ,

    output                              nwr_req                    ,
    output                              rfw_req                    ,
    output                              fwr_req                    ,
    output                              vwr_req                    ,
    (* MARK_DEBUG="true" *)output                              bwr_req                    ,
    (* MARK_DEBUG="true" *)output reg         [  28:0]         pcm_wr_addr                ,

    output                              nrd_req                    ,
    output                              vrd_req                    ,
    (* MARK_DEBUG="true" *)output                              brd_req                    ,
    (* MARK_DEBUG="true" *)output reg         [  28:0]         pcm_rd_addr                ,

    (* MARK_DEBUG="true" *)output             [   3:0]         bn                         ,  // burst length

    output                              pwrup_req                  ,
    input                               pwrup_ack                  ,
    output                              pwrdown_req                ,
    input                               pwrdown_ack                ,

    output                              cstm_req                   ,
    input                               cstm_ack                   ,
    output                              catm_req                   ,
    input                               catm_ack                   ,
    output                              wltm_req                   ,
    input                               wltm_ack                   ,
    output                              rdptm_req                  ,
    input                               rdptm_ack                  ,
    output                              dqrdtm_req                 ,
    input                               dqrdtm_ack                 ,
    output                              dqwrtm_req                 ,
    input                               dqwrtm_ack                 ,
    output                              PCM_ODT                    ,
    output                              PCM_WAKE                        
    
);

localparam                              IDLE            = 5'd0     ;
localparam                              PWRUP           = 5'd1     ;
localparam                              CSTM            = 5'd2     ;
localparam                              CATM            = 5'd3     ;
localparam                              CFG_MRX         = 5'd4     ;
localparam                              MRX_TMOD        = 5'd5     ;
localparam                              ZQCL            = 5'd6     ;
localparam                              ZQCL_WAIT       = 5'd7     ;
localparam                              WLTM_PRE        = 5'd8     ;
localparam                              WLTM_WAIT       = 5'd9     ;
localparam                              WLTM_EXIT       = 5'd10    ;
localparam                              WLTM_EXIT_WAIT  = 5'd11    ;
localparam                              RDPTM           = 5'd12    ;
localparam                              DQRDTM          = 5'd13    ;
localparam                              DQWRTM          = 5'd14    ;
localparam                              DQVFTM          = 5'd15    ;
localparam                              DQVFTM_WAIT     = 5'd16    ;
localparam                              DQVFTM_EXIT     = 5'd17    ;
localparam                              DQVFTM_EXIT_WAIT= 5'd18    ;
localparam                              WORK_PHASE      = 5'd19    ;
localparam                              SELID           = 5'd20    ;

localparam                              WRRD_IDLE       = 4'd0     ;
localparam                              RD_CMD          = 4'd1     ;
localparam                              RD_DATA         = 4'd2     ;
localparam                              RD_CMD_END      = 4'd3     ;
localparam                              WR_CMD          = 4'd4     ;
localparam                              WR_CMD_END      = 4'd5     ;
localparam                              MRR_CMD         = 4'd6     ;
localparam                              MRR_END         = 4'd7     ;
localparam                              MRS_CMD         = 4'd8     ;
localparam                              WR_WAIT         = 4'd9     ;

reg                    [   4:0]         c_init_state               ;
reg                    [   4:0]         n_init_state               ;
reg                    [   2:0]         mrx_cnt                    ;
reg                    [  10:0]         time_cnt                   ;

reg                    [   3:0]         c_work_state               ;
reg                    [   3:0]         n_work_state               ;
reg                    [   7:0]         r_rx_cmd                   ;
reg                                     r_rx_cmd_vld               ;
reg                    [  28:0]         r_rx_addr                  ;
reg                    [  28:0]         r_rx_len                   ;
reg                    [  28:0]         len_cnt                    ;
reg                    [  31:0]         wait_cnt                   ;   

parameter CLK_PERIOD = 1000000000/SYSCLK_FREQ;
parameter WAIT_NUM = 780/CLK_PERIOD - 5 -10;                // different addr max 780 ns ; -5 due to WL'; -7 due to exprience
parameter WAIT_NUM_FW = 680/CLK_PERIOD - 5 -11;

assign rx_cmd_ready = (n_work_state == WRRD_IDLE);
//----------------------Initialization Sequence & Train-----------------------
always @ (posedge clk or negedge reset_n)begin
  if (!reset_n)
    c_init_state <= IDLE;
  else
    c_init_state <= n_init_state;
end

always @ ( * )begin
  case (c_init_state)
    IDLE : begin
      if(IDELAYCTRL_RDY) n_init_state = PWRUP;
      else n_init_state = IDLE;
    end
    PWRUP : begin
      if(pwrup_ack) n_init_state = CFG_MRX;
      else n_init_state = PWRUP;
    end
    CSTM : begin
      if(cstm_ack) n_init_state = WORK_PHASE;
      else n_init_state = CSTM;
    end
    CATM : begin
      if(catm_ack) n_init_state = WORK_PHASE;
      else n_init_state = CATM;
    end
    CFG_MRX : begin
      if(trans_done) n_init_state = MRX_TMOD;
      else n_init_state = CFG_MRX;
    end
    MRX_TMOD : begin
      if(mrx_cnt==3'h6 && &time_cnt[3:0]) n_init_state = ZQCL;
      else if(&time_cnt[3:0]) n_init_state = CFG_MRX;
      else n_init_state = MRX_TMOD;
    end
    ZQCL : begin
      if(trans_done) n_init_state = ZQCL_WAIT;
      else n_init_state = ZQCL;
    end
    ZQCL_WAIT : begin
      if(&time_cnt[9:0]) n_init_state = SELID;
      else n_init_state = ZQCL_WAIT;
    end
    //MR3        : n_init_state = (trans_done)? MR3_WAIT : MR3;
    //DLLK_WAIT  : n_init_state = (&time_cnt[6:0])?  : DLLK_WAIT;
    WLTM_PRE : begin
      //if(trans_done) n_init_state = WLTM_WAIT;
      if(r_rx_cmd_vld & (r_rx_cmd[7:4] == 4'b1010) )
        n_init_state = WLTM_WAIT;
      else n_init_state = WLTM_PRE;
    end
    WLTM_WAIT : begin
      //if(wltm_ack) n_init_state = WLTM_EXIT;
      if(r_rx_cmd_vld & (r_rx_cmd[7:4] == 4'b1010) )
        n_init_state = WLTM_EXIT;
      else n_init_state = WLTM_WAIT;
    end
    WLTM_EXIT : begin
      if(trans_done) n_init_state = WLTM_EXIT_WAIT;
      else n_init_state = WLTM_EXIT;
    end
    WLTM_EXIT_WAIT : begin
      //if(&time_cnt[6:0]) n_init_state = RDPTM;
      if(&time_cnt[6:0]) n_init_state = WORK_PHASE;
      else n_init_state = WLTM_EXIT_WAIT;
    end
    //RDPTM : begin
    //  if(rdptm_ack) n_init_state = DQRDTM;
    //  else n_init_state = RDPTM;
    //end
    DQRDTM : begin
      if(dqrdtm_ack) n_init_state = DQWRTM;
      else n_init_state = DQRDTM;
    end
    DQWRTM : begin
      if(dqwrtm_ack) n_init_state = DQVFTM;
      else n_init_state = DQWRTM;
    end
    DQVFTM : begin
      if(trans_done) n_init_state = DQVFTM_WAIT;
      else n_init_state = DQVFTM;
    end
    DQVFTM_WAIT : begin
      if(&time_cnt[5:0]) n_init_state = DQVFTM_EXIT;
      else n_init_state = DQVFTM_WAIT;
    end
    DQVFTM_EXIT : begin
      if(trans_done) n_init_state = DQVFTM_EXIT_WAIT;
      else n_init_state = DQVFTM_EXIT;
    end
    DQVFTM_EXIT_WAIT : begin
      if(&time_cnt[5:0]) n_init_state = SELID;
      else n_init_state = DQVFTM_EXIT_WAIT;
    end

    //SETID : begin
    //  if(trans_done) n_init_state = SELID;
    //  else n_init_state = SETID;
    //end
    SELID : begin
      if(trans_done) n_init_state = WORK_PHASE;
      else n_init_state = SELID;
    end
    WORK_PHASE : begin
        if(r_rx_cmd_vld & (r_rx_cmd[7:4] == 4'b1000) )
            n_init_state = CSTM;
        else if(r_rx_cmd_vld & (r_rx_cmd[7:4] == 4'b1001) )
            n_init_state = CATM;
        else if(r_rx_cmd_vld & (r_rx_cmd[7:4] == 4'b1010) )
            n_init_state = WLTM_PRE;
        else
            n_init_state = WORK_PHASE;
    end
    default : n_init_state = IDLE;
  endcase
end

//assign PCM_ODT = ((c_init_state == WORK_PHASE) || (c_init_state == WLTM_WAIT))? 1'b1 : (c_init_state == PWRUP || c_init_state == IDLE)? 1'bz : 1'b0;
assign PCM_ODT = 1'b0;
//assign PCM_ODT = ((c_work_state == WR_CMD) || (c_work_state == WR_CMD_END);
assign PCM_WAKE = 1'b0;
assign pwrup_req = c_init_state == PWRUP;
assign pwrdown_req = rx_cmd_vld & rx_cmd[7:6] == 2'b11;
assign cstm_req = c_init_state == CSTM;
assign catm_req = c_init_state == CATM;
assign zqcl_req = c_init_state == ZQCL;
assign wltm_req = c_init_state == WLTM_WAIT;
assign rdptm_req = c_init_state == RDPTM;
assign dqrdtm_req = c_init_state == DQRDTM;
assign dqwrtm_req = c_init_state == DQWRTM;
assign selid_req = c_init_state == SELID;

always @ (posedge clk)begin
  case(c_init_state)
    MRX_TMOD   : mrx_cnt <= mrx_cnt + &time_cnt[3:0];
    CFG_MRX    : mrx_cnt <= mrx_cnt;
    default    : mrx_cnt <= 3'b0;
  endcase
end

always @ (posedge clk)begin
  case(c_init_state)
    CFG_MRX    : begin
      mrs_req <= (trans_done)? 1'b0 : 1'b1;
      case(mrx_cnt)
        3'h0 : begin
          mrs_addr <= 29'h1;//mr0
          mrs_data <= {3'b0,tRRL,4'b0};
        end
        3'h1 : begin
          mrs_addr <= 29'h10;//mr4
          mrs_data <= {3'b0,tDLLK,2'b01,8'h3};
        end
        3'h2 : begin
          mrs_addr <= 29'h40;//mr6
          mrs_data <= {16'b0};
        end
        3'h3 : begin
          mrs_addr <= 29'h20;//mr5
          mrs_data <= {3'b011,13'b0};  // Rtt_park = RZQ/6
        end
        3'h4 : begin
          mrs_addr <= 29'h2;//mr1
          mrs_data <= {4'b0000,2'b00,tARL,1'b0};
        end
        3'h5 : begin
          mrs_addr <= 29'h4;//mr2
          mrs_data <= {6'b0,3'b000,4'b0,3'd2};
        end
        3'h6 : begin
          mrs_addr <= 29'h8;//mr3
          mrs_data <= {2'b11,14'b0};
        end
        default    : begin
          mrs_addr <= mrs_addr;
          mrs_data <= mrs_data;
        end
      endcase
    end
    //MR3 : begin
    //  mrs_req <= (trans_done)? 1'b0 : 1'b1;
    //  mrs_addr <= 29'h8;//mr3  dllreset must wait DLLK time
    //  mrs_data <= {16'b0};
    //end
    WLTM_PRE :begin
      mrs_req  <= (trans_done)? 1'b0 : 1'b1;
      mrs_addr <= 29'h4;//mr2
      mrs_data <= {2'b01,14'b0};
    end
    WLTM_EXIT :begin
      mrs_req  <= (trans_done)? 1'b0 : 1'b1;
      mrs_addr <= 29'h4;//mr2
      mrs_data <= {6'b0,3'b100,4'b0,3'b0};
    end
    DQVFTM : begin
      mrs_req  <= (trans_done)? 1'b0 : 1'b1;
      mrs_addr <= 29'h40;//mr6 
      mrs_data <= {8'b0,1'b1,7'b0};//VFDQ ENABLE
    end
    DQVFTM_EXIT : begin
      mrs_req  <= (trans_done)? 1'b0 : 1'b1;
      mrs_addr <= 29'h40;//mr6 
      mrs_data <= {16'b0};//VFDQ DISABLE
    end
    WORK_PHASE : begin
      if(c_work_state == MRS_CMD)begin
        mrs_req  <= (trans_done)? 1'b0 : 1'b1;
        mrs_addr <= r_rx_addr;
        mrs_data <= rx_len[15:0]; // use high 16bit, easy for test
      end
    end
    default : begin
      mrs_req  <= 1'b0;
      mrs_addr <= mrs_addr;
      mrs_data <= mrs_data;
    end
  endcase
end

always @ (posedge clk)begin
  case(c_init_state)
    MRX_TMOD : begin 
      time_cnt <= time_cnt + 1'b1;
      if(&time_cnt[3:0]) time_cnt <= 'b0;
    end
    ZQCL_WAIT  : begin 
      time_cnt <= time_cnt + 1'b1;
      if(&time_cnt[9:0]) time_cnt <= 'b0; 
    end
    //DLLK_WAIT  : begin
    //  time_cnt <= time_cnt + 1'b1;
    //  if(&time_cnt[9:0]) begin time_end <= 1'b1; time_cnt <= 'b0; end
    //  else time_end <= 1'b0;
    //end
    WLTM_EXIT_WAIT : begin
      time_cnt <= time_cnt + 1'b1;
      if(&time_cnt[6:0]) time_cnt <= 'b0; 
    end
    DQVFTM_WAIT : begin
      time_cnt <= time_cnt + 1'b1;
      if(&time_cnt[5:0]) time_cnt <= 'b0; 
    end
    DQVFTM_EXIT_WAIT : begin
      time_cnt <= time_cnt + 1'b1;
      if(&time_cnt[5:0]) time_cnt <= 'b0;
    end
    default    : begin
      time_cnt <= 'b0;
    end
  endcase
end

//--------------------------------write & read & mrs & mrr-----------------------------
//signal latch
always @ (posedge clk or negedge reset_n)begin
  r_rx_cmd_vld <= rx_cmd_vld;
  if(!reset_n)begin
    r_rx_addr <= 'b0;
    r_rx_len <= 'b0;
    r_rx_cmd <= 'b0;
  end else if(rx_cmd_vld && (c_work_state == WRRD_IDLE) )begin
    r_rx_addr <= rx_addr;
    r_rx_len <= rx_len;
    r_rx_cmd <= rx_cmd;
  end 
end

always @ (posedge clk or negedge reset_n)begin
  if (!reset_n)
    c_work_state <= WRRD_IDLE;
  else
    c_work_state <= n_work_state;
end

always @ (*)begin
  if(c_init_state == WORK_PHASE)begin
    case (c_work_state)
      WRRD_IDLE : begin
        if(r_rx_cmd_vld)begin
          n_work_state = (r_rx_cmd[7:3] == 5'b00000)? RD_CMD  : 
                         (r_rx_cmd[7:3] == 5'b00010)? WR_CMD  : 
                         (r_rx_cmd[7:3] == 5'b00001)? MRR_CMD : 
                         (r_rx_cmd[7:3] == 5'b00011)? MRS_CMD : 
                         (r_rx_cmd[7:3] == 5'b00110)? WR_CMD  : WRRD_IDLE;
        end else 
          n_work_state = WRRD_IDLE;
      end
      RD_CMD : begin
         n_work_state = (trans_done)? RD_DATA : RD_CMD;
      end
      RD_DATA : begin
        if(cmd_ack)
          n_work_state = RD_CMD_END;
        else 
          n_work_state = RD_DATA;
      end
      RD_CMD_END : begin
        if(r_rx_cmd[2]) begin //burst operation
            if((len_cnt == r_rx_len[28:4]) || ~(|r_rx_len[28:4]))
                n_work_state = WRRD_IDLE;
            else 
                n_work_state = RD_CMD;
        end else begin
            if(len_cnt == r_rx_len)
                n_work_state = WRRD_IDLE;
            else 
                n_work_state = RD_CMD;
        end
      end
      WR_CMD : begin
        n_work_state = (trans_done)? WR_CMD_END : WR_CMD;
      end
      WR_CMD_END : begin
        if(cmd_ack)begin
            if(r_rx_cmd[2] ) begin
                if((len_cnt == r_rx_len[28:3]) || ~(|r_rx_len[28:3]) )
                    n_work_state = WRRD_IDLE;
                else
                    n_work_state = WR_CMD;        // TBD: test burst write internal
            end else
                n_work_state = WR_WAIT;
        end else 
          n_work_state = WR_CMD_END;
      end
      WR_WAIT : begin
        if(fwr_en ? (wait_cnt == WAIT_NUM_FW) : (wait_cnt == WAIT_NUM)) begin
            if(((len_cnt == r_rx_len) || r_rx_cmd[2] ))//---------------|| r_rx_cmd[2]???????
                n_work_state = WRRD_IDLE;
            else
                n_work_state = WR_CMD;
        end else 
            n_work_state = WR_WAIT;
      end
      MRR_CMD : begin
         n_work_state = (trans_done)? MRR_END : MRR_CMD;
      end
      MRR_END : begin
        if(cmd_ack)
          n_work_state = WRRD_IDLE;
        else 
          n_work_state = MRR_END;
      end
      MRS_CMD : begin
         n_work_state = (trans_done)? WRRD_IDLE : MRS_CMD;
      end
      default : begin
        n_work_state = WRRD_IDLE;
      end
    endcase
  end else begin
    n_work_state = WRRD_IDLE;
  end
end

always @ (posedge clk or negedge reset_n)begin
    if (!reset_n) 
        wait_cnt <= 32'h0;
    else if(c_work_state == WR_WAIT)
        wait_cnt <= wait_cnt + 1;
    else
        wait_cnt <= 32'h0;
end

always @ (posedge clk)begin
  case(c_work_state)
    WRRD_IDLE : len_cnt <= 'b0;
    RD_CMD    : len_cnt <= len_cnt + trans_done;
    WR_CMD    : len_cnt <= len_cnt + trans_done;
    default   : len_cnt <= len_cnt;
  endcase
end

always @ (posedge clk)begin
  case(c_work_state)//pcm_wr_addr = {wr_addr[24:0],BA[3:0]}!!!
    WRRD_IDLE  : pcm_wr_addr <= r_rx_addr;
    WR_CMD_END : pcm_wr_addr <= pcm_wr_addr + (cmd_ack ? bn+1'b1 : 1'b0);
    default    : pcm_wr_addr <= pcm_wr_addr;
  endcase
end

//assign bn      = r_rx_cmd[2] ? r_rx_len[3:0] : 4'h0;
assign bn      = r_rx_cmd[2]? (r_rx_cmd[4]? 4'h7 : 4'hf) : 4'h0;

always @ (posedge clk)begin
  if(c_init_state == WORK_PHASE)begin
    case(c_work_state)
      WRRD_IDLE  : pcm_rd_addr <= r_rx_addr;
      RD_CMD_END : pcm_rd_addr <= pcm_rd_addr + bn + 1'b1;
      default    : pcm_rd_addr <= pcm_rd_addr;
    endcase
  end else
    pcm_rd_addr <= 'b0;
end

assign nwr_req = ( c_work_state == WR_CMD ) && (r_rx_cmd[2:1] == 2'b00);
assign nrd_req = ( c_work_state == RD_CMD ) && (r_rx_cmd[2:1] == 2'b00);
assign vwr_req = ( c_work_state == WR_CMD ) && (r_rx_cmd[2:1] == 2'b01);
assign vrd_req = ( c_work_state == RD_CMD ) && (r_rx_cmd[2:1] == 2'b01);
assign bwr_req = ( c_work_state == WR_CMD ) && (r_rx_cmd[2:1] == 2'b10);
assign brd_req = ( c_work_state == RD_CMD ) && (r_rx_cmd[2:1] == 2'b10);
assign rfw_req = ( c_work_state == WR_CMD ) && (r_rx_cmd[2:1] == 2'b11);

assign fwr_req = 1'b0;

assign mrr_req = c_work_state == MRR_CMD;
assign mrr_addr = (c_work_state == MRR_CMD)? r_rx_addr : 'b0;


//正式工作前将RTT(WR)、RTT(NOM)、RTT(PARK)通过各自的MR寄存器使能好，在读写时置高ODT引脚，激活RTT(NOM)�????
//非读写时，拉低ODT引脚，激活RTT(PARK)
//RTT(WR)功能优先级高于RTT(NOM)、RTT(PARK)，不用管RTT(WR)，提前配置好即可。不论ODT引脚状�?�如何，RTT(WR)有效�????


//--------------------------axi_stream_interface-------------------
wire wr_ack,rd_ack,rd_ack_axi,axi_tx_tlast_sys;

assign wr_ack = ((c_work_state == WR_CMD_END | c_work_state == WR_WAIT) & n_work_state == WRRD_IDLE);
assign rd_ack = (c_work_state == RD_CMD_END & n_work_state == WRRD_IDLE);

sync_pu u_rd_ack_axi (.tx_clk(clk), .rx_clk(axi_clk), .rst_n(reset_n), .din(rd_ack), .dout(rd_ack_axi) );
sync_pu u_axi_tx_tlast_sys  (.tx_clk(axi_clk), .rx_clk(clk), .rst_n(axi_rstn), .din(axi_tx_tlast & axi_tx_tvalid & axi_tx_tready), .dout(axi_tx_tlast_sys) );

//assign ack_interrupt = wr_ack | axi_tx_tlast_sys;
assign ack_interrupt = wr_ack | rd_ack;

assign axi_rx_tready = ~ wfifo_full;
assign pcm_wr_data = axi_rx_tdata;
assign pcm_wr_data_vld = axi_rx_tvalid & axi_rx_tready;

reg        rd_flag;
reg [15:0] rd_counter,axi_counter;
wire [  28:0] axi_len;

dff_pipe #( .DWIDTH(29)) u_rfifo_rvalid ( .clk(axi_clk), .rst_n(axi_rstn), .en(1'b1), .din(r_rx_len), .dout(axi_len) );

always @ (posedge axi_clk or negedge axi_rstn)begin
  if(!axi_rstn)
    rd_flag <= 1'd0;
  //else if(rfifo_rden && rd_counter == 16'd575)//4.5kByte
  else if(rfifo_rden && rd_counter == {axi_len,2'b0}-1'b1)//4.5kByte
    rd_flag <= 1'd0;
  else if(rd_ack_axi)
    rd_flag <= 1'd1;
end

always @ (posedge axi_clk)begin
  if(rd_flag) 
    rd_counter <= rd_counter + rfifo_rden;
  else 
    rd_counter <= 'b0;
end

always @ (posedge axi_clk or negedge axi_rstn)begin
  if(!axi_rstn) 
    axi_counter <= 'b0;
  else if(axi_tx_tlast && axi_tx_tvalid && axi_tx_tready)
    axi_counter <= 'b0;
  else if(axi_tx_tvalid && axi_tx_tready) 
    axi_counter <= axi_counter + 1'b1;
end
  
assign axi_tx_tdata = rfifo_rdata;
//assign rfifo_rden = ~rfifo_empty & rd_flag & axi_tx_tready;
assign rfifo_rden   =  rd_flag & axi_tx_tready;
assign axi_tx_tkeep = 8'hFF;

always @ (posedge axi_clk or negedge axi_rstn)begin
  if(!axi_rstn)
    axi_tx_tlast <= 1'b0;
  //else if(axi_tx_tvalid && axi_tx_tready && axi_counter==16'd575)
  else if(axi_tx_tvalid && axi_tx_tready && axi_counter=={axi_len,2'b0}-1'b1)
    axi_tx_tlast <= 1'b0;
  //else if(axi_tx_tvalid && axi_tx_tready && axi_counter==16'd574)
  else if(axi_tx_tvalid && axi_tx_tready && axi_counter=={axi_len,2'b0}-2'd2)
    axi_tx_tlast <= 1'b1;
end

always @ (posedge axi_clk or negedge axi_rstn)begin
  if(!axi_rstn)
    axi_tx_tvalid <= 1'b0;
  //else if(axi_tx_tvalid && axi_tx_tready && axi_counter==16'd575)
  else if(axi_tx_tvalid && axi_tx_tready && axi_counter=={axi_len,2'b0}-1'b1)
    axi_tx_tvalid <= 1'b0;
  else if(rd_flag & axi_tx_tready)
    axi_tx_tvalid <= 1'b1;
end

endmodule