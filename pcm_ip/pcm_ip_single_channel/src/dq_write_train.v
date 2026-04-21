module dq_write_train(
    input                               clk                        ,
    input                               reset_n                    ,
  
    input                               dqwrtm_req                 ,
    output                              dqwrtm_ack                 ,
    
    output reg                          vwr_req                    ,
    output reg         [  28:0]         pcm_wr_addr                ,
    output             [  63:0]         pcm_wr_data                ,
    output                              pcm_wr_data_vld            ,

    output reg                          vrd_req                    ,
    input              [  63:0]         pcm_rd_data                ,
    input                               pcm_rd_data_vld            ,

    input                               trans_done                 ,
    input                               cmd_ack                    ,
    
    output                              en_vtc_odelay_dq           ,
    output             [   8:0]         cntvaluein_odelay_dq       ,
    output                              ld_odelay_dq                

);

localparam                              IDLE            = 3'd0     ;
localparam                              WRITE_DATA      = 3'd1     ;
localparam                              VOLATILE_WRITE  = 3'd2     ;
localparam                              VOLATILE_READ   = 3'd3     ;
localparam                              DQ_TRAIN        = 3'd4     ;
localparam                              TRAIN_DONE      = 3'd5     ;

reg                    [   2:0]         c_state                    ;
reg                    [   2:0]         n_state                    ;
reg                    [ 255:0]         pcm_wr_data_tmp            ;
reg                    [   1:0]         data_cnt                   ;
reg                    [   1:0]         data_cnt_d                 ;
reg                    [ 255:0]         rd_data_shf                ;
reg                    [   2:0]         hit_cnt                    ;
reg                                     data_ok                    ;
reg                    [  26:0]         cntvaluein_odelay_shf      ;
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
      if(dqwrtm_req)
        n_state = WRITE_DATA;
      else
        n_state = IDLE;
    end
    WRITE_DATA : begin
      if(&data_cnt[1:0] && pcm_wr_data_vld) 
        n_state = VOLATILE_WRITE;
      else 
        n_state = WRITE_DATA;
    end
    VOLATILE_WRITE : begin
      if(cmd_ack) 
        n_state = VOLATILE_READ;
      else 
        n_state = VOLATILE_WRITE;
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
        n_state = TRAIN_DONE;
      else if(train_again_d && delay_cmd_rdy) 
        n_state = WRITE_DATA;
      else 
        n_state = DQ_TRAIN;
    end
    TRAIN_DONE : begin
      n_state = IDLE;
    end
    default : n_state = IDLE;
  endcase
end

//write data
always @ (posedge clk)begin
  case(c_state)
    IDLE : begin
      vwr_req <= 1'b0;
      pcm_wr_addr <= 'b0;
      pcm_wr_data_tmp <= 256'haa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55_aa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55;
    end
    WRITE_DATA : begin
      pcm_wr_data_tmp <= {64'b0,pcm_wr_data_tmp[255:64]};
    end
    VOLATILE_WRITE : begin
      vwr_req <= (cmd_ack)? 1'b0 : 1'b1;
      pcm_wr_data_tmp <= 256'haa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55_aa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55;
    end
    default : begin
      vwr_req <= 1'b0;
      pcm_wr_addr <= pcm_wr_addr;
      pcm_wr_data_tmp <= pcm_wr_data_tmp;
    end
  endcase
end

assign pcm_wr_data = pcm_wr_data_tmp[63:0];
assign pcm_wr_data_vld = c_state == WRITE_DATA;

always @ (posedge clk)begin
  case(c_state)
    WRITE_DATA : data_cnt <= data_cnt + pcm_wr_data_vld;
    DQ_TRAIN   : data_cnt <= data_cnt + pcm_rd_data_vld;
    default    : data_cnt <= 'b0;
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
      rd_data_shf <= {rd_data_shf[191:0],pcm_rd_data};
  end else begin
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
    train_again <= 1'b0;
    data_ok <= 1'b0;
    delay_cnt_in <= 9'b0;
    cntvaluein_odelay_shf <= 27'b0;
    delay_cmd_req <= 1'b0;
  end else if(c_state == DQ_TRAIN)begin
    if(~|hit_cnt && data_cnt_d == 2'h3)begin
      train_again <= 1'b1;
      delay_cmd_req <= 1'b1;
      delay_cnt_in <= delay_cnt_in + 3'd5;
      if(rd_data_shf == 256'haa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55_aa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55)begin
      //if(rd_data_shf == 256'h4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444)begin
        cntvaluein_odelay_shf <= {cntvaluein_odelay_shf[17:0],delay_cnt_in};
        hit_cnt <= hit_cnt + 1'b1;
      end
    end else if(hit_cnt == 3'h1 && data_cnt_d == 2'h3)begin
      delay_cmd_req <= 1'b1;
      if(rd_data_shf == 256'haa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55_aa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55)begin
      //if(rd_data_shf == 256'h4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_7777_7777_7777_7777)begin
        cntvaluein_odelay_shf <= {cntvaluein_odelay_shf[17:0],delay_cnt_in};
        hit_cnt <= hit_cnt + 1'b1;
        train_again <= 1'b1;
        delay_cnt_in <= delay_cnt_in + 3'd5;
      end else begin
        data_ok <= 1'b1;
        delay_cnt_in <= cntvaluein_odelay_shf[8:0];
      end
    end else if(hit_cnt == 3'h2 && data_cnt_d == 2'h3)begin
      data_ok <= 1'b1;
      delay_cmd_req <= 1'b1;
      if(rd_data_shf == 256'haa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55_aa55_aa55_55aa_55aa_55aa_55aa_aa55_aa55)begin
      //if(rd_data_shf == 256'h4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444_4444)begin
        delay_cnt_in <= cntvaluein_odelay_shf[8:0];
      end else begin
        delay_cnt_in <= cntvaluein_odelay_shf[17:9];
      end
    end else begin
      delay_cmd_req <= 1'b0;
    end
  end else begin
    train_again <= 1'b0;
    delay_cmd_req <= 1'b0;
  end
end

assign dqwrtm_ack = c_state == TRAIN_DONE;

delay_cmd delay_cmd_u0 (
    .clk                               (clk                       ),
    .rst_n                             (reset_n                   ),

    .cnt_in                            (delay_cnt_in              ),
    .delay_cmd_req                     (delay_cmd_req             ),
    .delay_cmd_rdy                     (delay_cmd_rdy             ),

    .cnt_delay                         (cntvaluein_odelay_dq      ),
    .en_vtc                            (en_vtc_odelay_dq          ),
    .ld_delay                          (ld_odelay_dq              )
);

endmodule