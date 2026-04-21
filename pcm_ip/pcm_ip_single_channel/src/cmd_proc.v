// company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-07-22
// version: 1.0
// description: process unpack cmd, support read check
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-07-22  | first version   
// --------------------------------------------------------------------------

module cmd_proc#(
    parameter                   DATA_WIDTH = 64
)(
    input                       sys_clk         ,
    input                       sys_rstn        ,
    // uart --> main_ctrl
    input   [7:0]               unpack_cmd      ,
    input                       unpack_cmd_valid,
    input   [28:0]              unpack_addr     ,
    input   [28:0]              unpack_len      ,
    input   [31:0]              unpack_data     ,
    input   [7:0]               unpack_strb     ,
    output  [7:0]               rx_cmd          ,
    output                      rx_cmd_valid    ,
    output  [28:0]              rx_addr         ,
    output  [28:0]              rx_len          ,
    output  [255:0]             rx_data         ,    // 32 byte data
    output  [31:0]              rx_strb         ,
    // uart <-- wr_ctrl
    input   [DATA_WIDTH-1:0]    pcm_rd_data ,
    input                       pcm_rd_valid,
    output  [DATA_WIDTH-1:0]    tx_data     ,    
    output                      tx_valid
);
    //`UART_CMD_DECLARE
    `include "pcm_ctrl_head.vh"
    parameter           IDLE            = 3'b000            ;
    parameter           READ_CHECK      = 3'b001            ;
    parameter           CHECK_WAIT      = 3'b010            ;
    parameter           CHECK_DONE      = 3'b011            ;

    // variable declaration
    reg     [2:0]               state               ;
    reg     [2:0]               nxt_state           ;
    reg     [28:0]              unpack_len_latch    ;
    reg     [31:0]              unpack_data_latch   ;   // used in read check, compare with read data

    reg     [31:0]              data_cnt            ;   // counter for receive data
    reg     [31:0]              err_cnt             ;   // total error count: byte number

    reg     [DATA_WIDTH-1:0]    tx_data_proc       ;   // tx data after check done
    reg                         tx_valid_proc      ;

    assign rx_cmd       = unpack_cmd        ;
    assign rx_cmd_valid = unpack_cmd_valid  ;
    assign rx_addr      = unpack_addr       ;
    assign rx_len       = unpack_len        ;
    assign rx_data      = {8{unpack_data[31:0]}}  ;
    assign rx_strb      = {8{unpack_strb[3:0]}}  ;

    always @(posedge sys_clk or negedge sys_rstn) begin 
        if (~sys_rstn) begin
            state <= IDLE;
        end else begin
            state <= nxt_state;
        end
    end

    always @(*) begin
        case(state)
            IDLE:begin
                if((rx_cmd == READ_ARRAY) && rx_cmd_valid)
                    nxt_state = READ_CHECK;
                else
                    nxt_state = IDLE;
            end
            READ_CHECK:begin
                if(data_cnt == (unpack_len_latch<<2))  // len*32/8
                    nxt_state = CHECK_WAIT;
                else
                    nxt_state = READ_CHECK;
            end
            CHECK_WAIT:begin                        // wait last data trans done
                if(data_cnt == 32'h60)
                    nxt_state = CHECK_DONE;
                else
                    nxt_state = CHECK_WAIT;
            end
            CHECK_DONE:begin
                if(data_cnt == 32'h3)
                    nxt_state = IDLE;
                else
                    nxt_state = CHECK_DONE;
            end
        endcase
    end

    always @(posedge sys_clk or negedge sys_rstn) begin 
        if(~sys_rstn) begin
            unpack_len_latch   <= 29'h0;
            unpack_data_latch  <= 32'h0;
        end else if((nxt_state == READ_CHECK) && (state == IDLE))begin
            unpack_len_latch   <= unpack_len;
            unpack_data_latch <= unpack_data;
        end
    end

    always @(posedge sys_clk or negedge sys_rstn) begin 
        if(~sys_rstn) begin
            data_cnt <= 32'h0;
            err_cnt  <= 32'h0;
        end else if((state == IDLE) && unpack_cmd_valid)begin
            data_cnt <= 32'h0;
            err_cnt  <= 32'h0;
        end else if((state != nxt_state)) begin
            data_cnt <= 32'h0;
        end else if((state == READ_CHECK) && pcm_rd_valid) begin
            data_cnt <= data_cnt + 1'b1;
            if(pcm_rd_data[7:0]   != unpack_data_latch[7:0]  )  err_cnt <= err_cnt + 1'b1;
            if(pcm_rd_data[15:8]  != unpack_data_latch[15:8] )  err_cnt <= err_cnt + 1'b1;
            if(pcm_rd_data[23:16] != unpack_data_latch[23:16])  err_cnt <= err_cnt + 1'b1;
            if(pcm_rd_data[31:24] != unpack_data_latch[31:24])  err_cnt <= err_cnt + 1'b1;
            if(pcm_rd_data[39:32] != unpack_data_latch[7:0]  )  err_cnt <= err_cnt + 1'b1;
            if(pcm_rd_data[47:40] != unpack_data_latch[15:8] )  err_cnt <= err_cnt + 1'b1;
            if(pcm_rd_data[55:48] != unpack_data_latch[23:16])  err_cnt <= err_cnt + 1'b1;
            if(pcm_rd_data[63:56] != unpack_data_latch[31:24])  err_cnt <= err_cnt + 1'b1;
        end else if((state == CHECK_WAIT) || (state == CHECK_DONE))begin
            data_cnt <= data_cnt + 1'b1;
        end
    end

    // tx data after proc: add check result
    always @(posedge sys_clk or negedge sys_rstn) begin
        if(~sys_rstn) begin
            tx_data_proc <= 64'h0;
            tx_valid_proc <= 1'b0;
        end else if(state == CHECK_DONE) begin
            tx_valid_proc <= 1'b1;
            case(data_cnt)
                3'h0:tx_data_proc <= {32'h5555_AAAA,32'h0};
                3'h1:tx_data_proc <= {32'h0,err_cnt};
                3'h2:tx_data_proc <= 64'h0;
                3'h3:tx_data_proc <= {32'h0,32'hAAAA_5555};
                default: tx_data_proc <= 64'h0;
            endcase
        end else begin
            tx_data_proc <= pcm_rd_data;
            tx_valid_proc <= pcm_rd_valid;
        end
    end

    assign tx_data = tx_data_proc;
    assign tx_valid = tx_valid_proc;
    
endmodule