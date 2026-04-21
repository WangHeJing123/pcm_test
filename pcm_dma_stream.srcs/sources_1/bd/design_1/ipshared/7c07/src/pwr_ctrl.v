// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-05-09
// version: 1.0
// description: switch between SDR and DDR: dq_w/rdata and DQ_in/out
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-05-09  | first version   
// --------------------------------------------------------------------------

/* @wavedrom power control sequence
{signal: [
  {name: 'pwr_up_req',                    wave: '010.........|.........|.....'},
  {name: 'pwr_down_req',                  wave: '0...........|.........10....'},
  {},
  {name: 'VDD/VDDQ/VDD_CLEAN/VDCK(1.2V)', wave: '0.1.........|.........|....0',period:1,node:'..a........................s'},
  {name: 'VPSH(3.3V)',                    wave: '0..1........|.........|...0.',period:1,node:'...b......................r'},
  {name: 'VPH(5.5V)',                     wave: '0...1.......|.........|..0..',period:1,node:'....c....................q'},
  {},
  {name: 'VNH(-4.5V)',                    wave: '1....0......|.........|.1...',period:1,node:'.....d..................p'},
  {},
  {name: 'RESET_n',                       wave: '0.....1.....|0..1.....|0....',period:1,node:'......e......i..j......n'},
  {name: 'CKE',                           wave: '0.......1...|0....1...|0....',period:1,node:'........f.........k.'},
  {},
  {name: 'CK_t',                          wave: 'x...........p......x....|.p......x........',period:0.5,node:'............g....................l'},
  {name: 'pcm_ready',                     wave: '0..........1|0.......1|0....',period:1,node:'...........h.........m'},
],
  edge:[
  'a~>b 100us','b~>c 200us','c~>d 100us','d~>e 100us','e~>f 800us','g<~>f max{10ns,5tck}','f~>h 70tCK',
  'i<->j tWP_RESET','j~>k 800us','k<~>l max{10ns,5tck}','k~>m 70tCK',
  'n~>p 100us','p~>q 100us','q~>r 100us','r~>s 100us'
],}
*/

module pwr_ctrl
#(
    parameter   CLK_FREQ        = 100000000          // 100MHz 
)(
    input                       clk                 , // same frequency with tck
    input                       rst_n               ,

    input                       pwr_up_req          , // inital power up request
    input                       pwr_down_req        , // power down request
    input                       rst_req             , // reset request during normal work

    output                      vdd_en              , // 1.2V
    output                      vpsh_en             , // 3.3V
    output                      vph_en              , // 5.3V
    output                      vnh_en              , // -4.5V

    output                      pcm_rst             , // RESET PAD
    output                      cke_pad             , // CKE PAD
    output                      pcm_ready             // indicate when can enter training mode
);
    // timing constraints
    parameter   T_VDD_VPSH      = ( 1 * CLK_FREQ )/10000   ; // 100us/10ns = tCK number
    parameter   T_VPSH_VPH      = ( 2 * CLK_FREQ )/10000   ;
    parameter   T_VPH_VNH       = ( 1 * CLK_FREQ )/10000   ;
    parameter   T_VNH_RESET     = ( 1 * CLK_FREQ )/10000   ;
    parameter   T_RESET_CKE     = ( 8 * CLK_FREQ )/10000   ;
    parameter   T_CKE_READY     = 70                ; // 70tck
    parameter   TWP_RESET       = ( 70  * CLK_FREQ ) / 1000000  ; // TBD

    // variable declaration
    parameter   IDLE            = 3'b000            ;
    parameter   VDD             = 3'b001            ;
    parameter   VPSH            = 3'b010            ;
    parameter   VPH             = 3'b011            ;
    parameter   VNH             = 3'b100            ;
    parameter   RESET           = 3'b101            ;
    parameter   CKE             = 3'b110            ;
    parameter   READY           = 3'b111            ;

    reg     [2:0]               state,nxt_state     ; // fsm_state
    reg                         pwr_up_req_latch    ;
    reg                         pwr_down_req_latch  ;
    reg                         rst_req_latch       ;
    wire                        pwrup_req_edge      ;
    wire                        pwrdown_req_edge    ;
    reg     [23:0]              cnt                 ; // delay counter
    reg     [23:0]              cnt_target          ; // fsm state jump delay counter target
    wire                        cnt_start           ;
    reg                         cnt_finish          ; // indicate counter to max value, only 1T in case fsm jump too big



edge_detect u_pwrup_req_edge    ( .clk(clk), .rst_n(rst_n), .din(pwr_up_req   ), .pos_edge(pwrup_req_edge  ), .neg_edge() );
edge_detect u_pwrdown_req_edge  ( .clk(clk), .rst_n(rst_n), .din(pwr_down_req ), .pos_edge(pwrdown_req_edge), .neg_edge() );


// req latch
always @(posedge clk or negedge rst_n) begin
    if (~rst_n) 
        rst_req_latch <= 1'b0;
    else if(state == READY) begin
        if(rst_req_latch)
            rst_req_latch <= 1'b0;
        else
            rst_req_latch <= rst_req;
    end
end

always @(posedge clk or negedge rst_n) begin
    if (~rst_n) 
        pwr_up_req_latch <= 1'b0;
    else if((state == IDLE) && pwrup_req_edge)
        pwr_up_req_latch <= pwrup_req_edge;
    else if(state == READY)
        pwr_up_req_latch <= 1'b0;
end

always @(posedge clk or negedge rst_n) begin
    if (~rst_n) 
        pwr_down_req_latch <= 1'b0;
    else if((state == READY) && pwrdown_req_edge)
        pwr_down_req_latch <= pwrdown_req_edge;
    else if(state == IDLE)
        pwr_down_req_latch <= 1'b0;
end

// fsm
always @(posedge clk or negedge rst_n) begin
    if (~rst_n) 
        state <= IDLE;
    else
        state <= nxt_state;
end

always @(*) begin 
    case(state)
        IDLE: begin
            if(pwrup_req_edge)
                nxt_state = VDD; 
            else
                nxt_state = IDLE;
        end
        VDD: begin
            if(cnt_finish) begin
                if(pwr_up_req_latch)
                    nxt_state = VPSH;
                else if(pwr_down_req_latch)
                    nxt_state = IDLE;
                else
                    nxt_state = IDLE;
            end else
                nxt_state = VDD;
        end
        VPSH: begin
            if(cnt_finish) begin
                if(pwr_up_req_latch)
                    nxt_state = VPH;
                else if(pwr_down_req_latch)
                    nxt_state = VDD;
                else
                    nxt_state = IDLE;
            end else
                nxt_state = VPSH;
        end
        VPH: begin
            if(cnt_finish) begin
                if(pwr_up_req_latch)
                    nxt_state = VNH;
                else if(pwr_down_req_latch)
                    nxt_state = VPSH;
                else
                    nxt_state = IDLE;
            end else
                nxt_state = VPH;
        end
        VNH: begin
            if(cnt_finish) begin
                if(pwr_up_req_latch || rst_req_latch)
                    nxt_state = RESET;
                else if(pwr_down_req_latch)
                    nxt_state = VPH;
                else
                    nxt_state = IDLE;
            end else
                nxt_state = VNH;
        end
        RESET: begin
            if(cnt_finish) begin
                if(pwr_up_req_latch || rst_req_latch)
                    nxt_state = CKE;
                else
                    nxt_state = IDLE;
            end else
                nxt_state = RESET;
        end
        CKE: begin
            if(cnt_finish) begin
                if(pwr_up_req_latch || rst_req_latch)
                    nxt_state = READY;
                else
                    nxt_state = IDLE;
            end else
                nxt_state = CKE;
        end
        READY: begin
            if(rst_req || pwrdown_req_edge)
                nxt_state = VNH;
            else
                nxt_state = READY;
        end
    endcase
end

// counter
assign cnt_start = (state != nxt_state) && (nxt_state != IDLE) && (nxt_state != READY);

always @(posedge clk or negedge rst_n) begin
    if (~rst_n)
        cnt_target <= 32'h0;
    else begin
        case(state)
            IDLE: if(nxt_state == VDD) cnt_target <= T_VDD_VPSH;
            VDD: begin 
                if(nxt_state == VPSH) 
                    cnt_target <= T_VPSH_VPH;
                else if(nxt_state == IDLE)
                    cnt_target <= 32'h0;
            end
            VPSH: begin 
                if(nxt_state == VPH)
                    cnt_target <= T_VPH_VNH;
                else if(nxt_state == VDD)
                    cnt_target <= T_VDD_VPSH;            // T_VDD_IDLE no delay
            end
            VPH: begin
                if(nxt_state == VNH)
                    cnt_target <= T_VNH_RESET;
                else if(nxt_state == VPSH)
                    cnt_target <= T_VPSH_VPH;            // T_VPH_IDLE no delay
            end
            VNH:begin
                if(nxt_state == RESET)
                    cnt_target <= T_RESET_CKE;
                else if(nxt_state == VPH)
                    cnt_target <= T_VPH_VNH;
            end
            RESET: if(nxt_state == CKE) cnt_target <= T_CKE_READY;
            READY: begin 
                if(nxt_state == VNH) begin 
                    cnt_target <= T_VNH_RESET;             
                end
            end
        endcase
    end
end

always @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
        cnt <= 32'h0;
        cnt_finish <= 1'b0;
    end else if(cnt_start) begin
        cnt <= 32'h1;
        cnt_finish <= 1'b0;
    end else if(cnt != 32'h0) begin
        if((cnt == cnt_target) )begin
            cnt <= 32'h0;
            cnt_finish <= 1'b1;
        end else begin
            cnt <= cnt + 1'b1;
            cnt_finish <= 1'b0;
        end
    end else if(cnt_target == 32'h0)
        cnt_finish <= 1'b1;
end

// module output
wire vdd_pre,vpsh_pre,vph_pre,vnh_pre,pcm_rstn_pre,cke_pre,pcm_ready_pre;

assign vdd_pre = (state != IDLE);
assign vpsh_pre = (state != IDLE) && (state != VDD);
assign vph_pre = (state != IDLE) && (state != VDD) && (state != VPSH);
assign vnh_pre = (state != IDLE) && (state != VDD) && (state != VPSH) && (state != VPH);
assign pcm_rstn_pre = (state != IDLE) && (state != VDD) && (state != VPSH) && (state != VPH) && (state != VNH);
assign cke_pre = (state == CKE) || (state == READY);
assign pcm_ready_pre = (state == READY);
// DFF incase glitch
wire vdd_en_pre;
wire vpsh_en_pre;
wire vph_en_pre;
wire vnh_en_pre;
dff_pipe #( .DWIDTH(1)) u_vdd       ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(vdd_pre),       .dout(vdd_en_pre) );
dff_pipe #( .DWIDTH(1)) u_vpsh      ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(vpsh_pre),      .dout(vpsh_en_pre) );
dff_pipe #( .DWIDTH(1)) u_vph       ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(vph_pre),       .dout(vph_en_pre) );
dff_pipe #( .DWIDTH(1)) u_vnh       ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(vnh_pre),       .dout(vnh_en_pre) );
dff_pipe #( .DWIDTH(1)) u_pcm_rstn  ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(pcm_rstn_pre),  .dout(pcm_rst) );
dff_pipe #( .DWIDTH(1)) u_cke       ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(cke_pre),       .dout(cke_pad) );
dff_pipe #( .DWIDTH(1)) u_pcm_ready ( .clk(clk), .rst_n(rst_n), .en(1'b1), .din(pcm_ready_pre), .dout(pcm_ready) );

assign vdd_en = ~vdd_en_pre;
assign vpsh_en = ~vpsh_en_pre;
assign vph_en = ~vph_en_pre;
assign vnh_en = ~vnh_en_pre;

endmodule