module dq_read_train(
    input                               clk                        ,
    input                               reset_n                    ,
  
    input                               dqrdtm_req                 ,
    output                              dqrdtm_ack                 ,
    input                               trans_done                 ,

    output reg                          mrs_req                    ,
    output reg         [  28:0]         mrs_addr                   ,
    output reg         [  31:0]         mrs_data                   ,
    
    output reg                          vrd_req                    ,
    input              [  63:0]         pcm_rd_data                ,
    input                               pcm_rd_data_vld            ,
    
    output reg                          bitslip_flag               ,

    output                              en_vtc_idelay_dq           ,
    output             [   8:0]         cntvaluein_idelay_dq       ,
    output                              ld_idelay_dq                

);

localparam                              IDLE            = 3'd0     ;
localparam                              MPR_ENTER       = 3'd1     ;
localparam                              MPR_ENTER_TMOD  = 3'd2     ;
localparam                              VOLATILE_READ   = 3'd3     ;
localparam                              DQ_TRAIN        = 3'd4     ;
localparam                              MPR_EXIT        = 3'd5     ;
localparam                              MPR_EXIT_TMOD   = 3'd6     ;
localparam                              TRAIN_DONE      = 3'd7     ;

reg                    [   2:0]         c_state                    ;
reg                    [   2:0]         n_state                    ;
reg                    [  10:0]         time_cnt                   ;
reg                                     time_end                   ;
reg                    [   1:0]         data_cnt                   ;
reg                    [   1:0]         data_cnt_d                 ;
reg                    [ 255:0]         rd_data_shf                ;
reg                    [   2:0]         hit_cnt                    ;
reg                                     data_ok                    ;
reg                    [  26:0]         cntvaluein_idelay_shf      ;
reg                    [   2:0]         bitslip_cnt                ;
reg                                     train_again                ;
reg                                     train_again_d              ;
reg                                     delay_cmd_req              ;
reg                    [   8:0]         delay_cnt_in               ;
wire                                    delay_cmd_rdy              ;

//DQ Read Train State Machine
always @ (posedge clk or negedge reset_n)begin
  if (!reset_n)
    c_state <= IDLE;
  else
    c_state <= n_state;
end

always @ ( * )begin
  case (c_state)
    IDLE : begin
      if(dqrdtm_req)
        n_state = MPR_ENTER;
      else
        n_state = IDLE;
    end
    MPR_ENTER : begin
      if(trans_done)
        n_state = MPR_ENTER_TMOD;
      else
        n_state = MPR_ENTER;
    end
    MPR_ENTER_TMOD : begin
      if(time_end)
        n_state = VOLATILE_READ;
      else
        n_state = MPR_ENTER_TMOD;
    end
    VOLATILE_READ : begin
      if(trans_done)
        n_state = DQ_TRAIN;
      else
        n_state = VOLATILE_READ;
    end
    DQ_TRAIN : begin
      //if(data_ok || delay_cnt_in == 9'd510)
      if(data_ok)
        n_state = MPR_EXIT;
      else if(train_again_d && delay_cmd_rdy)
        n_state = VOLATILE_READ;
      else
        n_state = DQ_TRAIN;
    end
    MPR_EXIT : begin
      if(trans_done)
        n_state = MPR_EXIT_TMOD;
      else
        n_state = MPR_EXIT;
    end
    MPR_EXIT_TMOD : begin
      if(time_end)
        n_state = TRAIN_DONE;
      else
        n_state = MPR_EXIT_TMOD;
    end
    TRAIN_DONE : begin
      n_state = IDLE;
    end
    default : n_state = IDLE;
  endcase
end

//Set MR2 A0=1 to enter MPR mode
//Set MR2 A0=0 to exit MPR mode
always @ (posedge clk)begin
  case(c_state)
    MPR_ENTER :begin
      mrs_req  <= (trans_done)? 1'b0 : 1'b1;
      mrs_addr <= 29'h4;//mr2
      mrs_data <= {16'b0,6'b0,3'b100,4'b0,3'b001};
    end
    MPR_EXIT :begin
      mrs_req  <= (trans_done)? 1'b0 : 1'b1;
      mrs_addr <= 29'h4;//mr2
      mrs_data <= {16'b0,6'b0,3'b100,4'b0,3'b0};
    end
    default : begin
      mrs_req  <= 1'b0;
      mrs_addr <= 29'h0;
      mrs_data <= 32'b0;
    end
  endcase
end

always @ (posedge clk)begin
  case(c_state)
    MPR_ENTER_TMOD , MPR_EXIT_TMOD : begin
      time_cnt <= time_cnt + 1'b1;
      if(&time_cnt[3:0]) time_end <= 1'b1;
      else time_end <= 1'b0;
    end
    default    : begin
      time_cnt <= 'b0;
      time_end <= 1'b0;
    end
  endcase
end

always @ (posedge clk)begin
  case(c_state)
    VOLATILE_READ : begin
      if(trans_done) 
        vrd_req <= 1'b0;
      else 
        vrd_req <= 1'b1;
    end
    default : begin
      vrd_req <= 1'b0;
    end
  endcase
end

//data load operation
always @ (posedge clk)begin
  if(c_state == DQ_TRAIN)begin
    if(pcm_rd_data_vld)
      data_cnt <= data_cnt + 1'b1;
      rd_data_shf <= {rd_data_shf[191:0],pcm_rd_data};
  end else begin
    data_cnt <= 'b0;
    rd_data_shf <= 'b0;
  end
end

always @ (posedge clk)begin
  data_cnt_d <= data_cnt;
  train_again_d <= train_again;
end

//bitslip & delay_cnt_in
always @ (posedge clk)begin
  if(c_state == IDLE)begin
    hit_cnt <= 3'b0;
    bitslip_flag <= 1'b0;
    bitslip_cnt <= 'b0;
    train_again <= 1'b0;
    data_ok <= 1'b0;
    delay_cnt_in <= 9'b0;
    cntvaluein_idelay_shf <= 27'b0;
    delay_cmd_req <= 1'b0;
  end else if(c_state == DQ_TRAIN)begin
    if(~|hit_cnt && data_cnt_d == 2'h3)begin
      train_again <= 1'b1;
      delay_cmd_req <= 1'b1;
      delay_cnt_in <= delay_cnt_in + 3'd5;
      if(rd_data_shf == 256'haa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55_aa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55)begin
      //if(rd_data_shf == 256'h4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444)begin
        cntvaluein_idelay_shf <= {cntvaluein_idelay_shf[17:0],delay_cnt_in};
        hit_cnt <= hit_cnt + 1'b1;
      //end else begin
      //  bitslip_flag <= 1'b1;
      //  bitslip_cnt <= bitslip_cnt + 1'b1;
      //  if(&bitslip_cnt)begin
      //    delay_cnt_in <= delay_cnt_in + 3'd5;
      //    delay_cmd_req <= 1'b1;
      //  end
      end
    end else if(hit_cnt == 3'h1 && data_cnt_d == 2'h3)begin
      delay_cmd_req <= 1'b1;
      if(rd_data_shf == 256'haa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55_aa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55)begin
      //if(rd_data_shf == 256'h4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444)begin
        cntvaluein_idelay_shf <= {cntvaluein_idelay_shf[17:0],delay_cnt_in};
        hit_cnt <= hit_cnt + 1'b1;
        train_again <= 1'b1;
        delay_cnt_in <= delay_cnt_in + 3'd5;
      end else begin
        data_ok <= 1'b1;
        delay_cnt_in <= cntvaluein_idelay_shf[8:0];
      end
    end else if(hit_cnt == 3'h2 && data_cnt_d == 2'h3)begin
      data_ok <= 1'b1;
      delay_cmd_req <= 1'b1;
      if(rd_data_shf == 256'haa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55_aa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55)begin
      //if(rd_data_shf == 256'h4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444)begin
        delay_cnt_in <= cntvaluein_idelay_shf[8:0];
      end else begin
        delay_cnt_in <= cntvaluein_idelay_shf[17:9];
      end
    end else begin
      bitslip_flag <= 1'b0;
      delay_cmd_req <= 1'b0;
    end
  end else begin
    bitslip_flag <= 1'b0;
    train_again <= 1'b0;
    delay_cmd_req <= 1'b0;
  end
end

assign dqrdtm_ack = c_state == TRAIN_DONE;

delay_cmd delay_cmd_u0 (
    .clk                               (clk                       ),
    .rst_n                             (reset_n                   ),

    .cnt_in                            (delay_cnt_in              ),
    .delay_cmd_req                     (delay_cmd_req             ),
    .delay_cmd_rdy                     (delay_cmd_rdy             ),

    .cnt_delay                         (cntvaluein_idelay_dq      ),
    .en_vtc                            (en_vtc_idelay_dq          ),
    .ld_delay                          (ld_idelay_dq              )
);

endmodule