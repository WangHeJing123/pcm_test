
module axi_lite_interface #
(
  parameter         SYSCLK_FREQ           = 25000000,
	parameter integer C_S_AXI_DATA_WIDTH	= 32,       // Width of S_AXI data bus
	parameter integer C_S_AXI_ADDR_WIDTH	= 5         // Width of S_AXI address bus
)
(
    // AXI4LITE signals
	input                                       S_AXI_ACLK          ,
	input                                       S_AXI_ARESETN       ,  // Design Note: reset must de-asserted during the first cycle of the clock
    
    // sys clk
    input                                       sys_clk             ,
    input                                       sys_rstn           ,

	input   [C_S_AXI_ADDR_WIDTH-1 : 0]          S_AXI_AWADDR        ,
	input   [2 : 0]                             S_AXI_AWPROT        ,
	input                                       S_AXI_AWVALID       ,
	output                                      S_AXI_AWREADY       ,
    
	(* MARK_DEBUG="true" *)input   [C_S_AXI_DATA_WIDTH-1 : 0]          S_AXI_WDATA         ,  
	input   [(C_S_AXI_DATA_WIDTH/8)-1 : 0]      S_AXI_WSTRB         ,
	input                                       S_AXI_WVALID        ,
	output                                      S_AXI_WREADY        ,
	
	output  [1 : 0]                             S_AXI_BRESP         ,
	output                                      S_AXI_BVALID        ,
	input                                       S_AXI_BREADY        ,
	
	input   [C_S_AXI_ADDR_WIDTH-1 : 0]          S_AXI_ARADDR        ,
	input   [2 : 0]                             S_AXI_ARPROT        ,
	input                                       S_AXI_ARVALID       ,
	output                                      S_AXI_ARREADY       ,
	
	output [C_S_AXI_DATA_WIDTH-1 : 0]           S_AXI_RDATA         ,
	output [1 : 0]                              S_AXI_RRESP         ,
	output                                      S_AXI_RVALID        ,
	input                                       S_AXI_RREADY        ,

    // User add port
    output                                      fwr_en            ,
    (* MARK_DEBUG="true" *)output reg[7:0]                             sys_cmd           ,
    (* MARK_DEBUG="true" *)output reg[28:0]                            sys_addr          ,
    (* MARK_DEBUG="true" *)output reg[28:0]                            sys_len           ,
    (* MARK_DEBUG="true" *)output reg                                  sys_cmd_vld       ,
    (* MARK_DEBUG="true" *)input                                       sys_cmd_ready     ,
    (* MARK_DEBUG="true" *)input                                       ack_interrupt     ,
    // debug signal
    output                                      sw_rst            ,
    output                                      wfifo_flush       ,
    output                                      rfifo_flush
);

    // local parameter for addressing 32 bit / 64 bit C_S_AXI_DATA_WIDTH
    // ADDR_LSB is used for addressing 32/64 bit registers/memories
    // ADDR_LSB = 2 for 32 bits (n downto 2)
    // ADDR_LSB = 3 for 64 bits (n downto 3)
    localparam integer ADDR_LSB = (C_S_AXI_DATA_WIDTH/32) + 1;
    localparam integer OPT_MEM_ADDR_BITS = 2;

    // AXI4LITE signals
    (* MARK_DEBUG="true" *)reg     [C_S_AXI_ADDR_WIDTH-1 : 0] 	        axi_awaddr          ;
    reg  	                                    axi_awready         ;
    reg  	                                    axi_wready          ;
    reg     [1 : 0] 	                        axi_bresp           ;
    reg  	                                    axi_bvalid          ;
    reg     [C_S_AXI_ADDR_WIDTH-1 : 0] 	        axi_araddr          ;
    reg  	                                    axi_arready         ;
    reg     [C_S_AXI_DATA_WIDTH-1 : 0] 	        axi_rdata           ;
    reg     [1 : 0] 	                        axi_rresp           ;
    reg  	                                    axi_rvalid          ;
    
    // Slave Registers
    reg     [C_S_AXI_DATA_WIDTH-1:0]	        slv_reg0            ;
    reg     [C_S_AXI_DATA_WIDTH-1:0]	        slv_reg1            ;
    reg     [C_S_AXI_DATA_WIDTH-1:0]	        slv_reg2            ;
    wire    [C_S_AXI_DATA_WIDTH-1:0]	        slv_reg3            ;
    wire     [C_S_AXI_DATA_WIDTH-1:0]	        slv_reg4            ;
    (* MARK_DEBUG="true" *)reg     [C_S_AXI_DATA_WIDTH-1:0]	        slv_reg5            ;
    (* MARK_DEBUG="true" *)reg     [C_S_AXI_DATA_WIDTH-1:0]	        slv_reg6            ;
    (* MARK_DEBUG="true" *)reg     [C_S_AXI_DATA_WIDTH-1:0]	        slv_reg7            ;
    reg     [C_S_AXI_DATA_WIDTH-1:0]	        slv_reg8            ;
    reg     [C_S_AXI_DATA_WIDTH-1:0]	        slv_reg9            ;
    reg     [C_S_AXI_DATA_WIDTH-1:0]	        slv_reg10           ;
    wire	                                    slv_reg_rden        ;
    (* MARK_DEBUG="true" *)wire	                                    slv_reg_wren        ;
    reg     [C_S_AXI_DATA_WIDTH-1:0]	        reg_data_out        ;
    
    integer	 byte_index ;   // for strb write

    reg	                                        aw_en               ;

    // I/O Connections assignments
    assign  S_AXI_AWREADY	= axi_awready           ;
    assign  S_AXI_WREADY	= axi_wready            ;
    assign  S_AXI_BRESP	    = axi_bresp             ;
    assign  S_AXI_BVALID	= axi_bvalid            ;
    assign  S_AXI_ARREADY	= axi_arready           ;
    assign  S_AXI_RDATA	    = axi_rdata             ;
    assign  S_AXI_RRESP	    = axi_rresp             ;
    assign  S_AXI_RVALID	= axi_rvalid            ;

    // Implement axi_awready generation
    always @( posedge S_AXI_ACLK ) begin
        if ( S_AXI_ARESETN == 1'b0 )
            begin
              axi_awready <= 1'b0;
              aw_en <= 1'b1;
            end 
        else
            begin    
                if (~axi_awready && S_AXI_AWVALID && S_AXI_WVALID && aw_en) begin
                    // slave is ready when awvalid and wvalid
                    axi_awready <= 1'b1;
                    aw_en <= 1'b0;
                end else if (S_AXI_BREADY && axi_bvalid) begin
                    aw_en <= 1'b1;
                    axi_awready <= 1'b0;
                end else begin
                  axi_awready <= 1'b0;
                end
            end 
    end       
    // Implement axi_awaddr latching
    always @( posedge S_AXI_ACLK ) begin
        if ( S_AXI_ARESETN == 1'b0 )
            axi_awaddr <= 0;
        else if (~axi_awready && S_AXI_AWVALID && S_AXI_WVALID && aw_en)
            axi_awaddr <= S_AXI_AWADDR;
    end       
    // Implement axi_wready generation
    always @( posedge S_AXI_ACLK ) begin
        if ( S_AXI_ARESETN == 1'b0 )
            axi_wready <= 1'b0;
        else
            begin    
                if (~axi_wready && S_AXI_WVALID && S_AXI_AWVALID && aw_en )  
                    axi_wready <= 1'b1;    
                else
                    axi_wready <= 1'b0;
            end 
    end       

    // Implement write response logic generation
    always @( posedge S_AXI_ACLK ) begin
      if ( S_AXI_ARESETN == 1'b0 )
        begin
          axi_bvalid  <= 0;
          axi_bresp   <= 2'b0;
        end 
      else
        begin    
          if (axi_awready && S_AXI_AWVALID && ~axi_bvalid && axi_wready && S_AXI_WVALID)
            begin
              // indicates a valid write response is available
              axi_bvalid <= 1'b1;
              axi_bresp  <= 2'b0; // 'OKAY' response 
            end                   // work error responses in future
          else
            begin
              if (S_AXI_BREADY && axi_bvalid) 
                //check if bready is asserted while bvalid is high) 
                //(there is a possibility that bready is always asserted high)   
                begin
                  axi_bvalid <= 1'b0; 
                end  
            end
        end
    end 

    // Implement axi_arready generation
    always @( posedge S_AXI_ACLK ) begin
      if ( S_AXI_ARESETN == 1'b0 )
        begin
          axi_arready <= 1'b0;
          axi_araddr  <= 32'b0;
        end 
      else
        begin    
          if (~axi_arready && S_AXI_ARVALID)
            begin
              // indicates that the slave has acceped the valid read address
              axi_arready <= 1'b1;
              // Read address latching
              axi_araddr  <= S_AXI_ARADDR;
            end
          else
            begin
              axi_arready <= 1'b0;
            end
        end 
    end       

    // Implement axi_arvalid generation 
    always @( posedge S_AXI_ACLK ) begin
      if ( S_AXI_ARESETN == 1'b0 )
        begin
          axi_rvalid <= 0;
          axi_rresp  <= 0;
        end 
      else
        begin    
          if (axi_arready && S_AXI_ARVALID && ~axi_rvalid)
            begin
              // Valid read data is available at the read data bus
              axi_rvalid <= 1'b1;
              axi_rresp  <= 2'b0; // 'OKAY' response
            end   
          else if (axi_rvalid && S_AXI_RREADY)
            begin
              // Read data is accepted by the master
              axi_rvalid <= 1'b0;
            end                
        end
    end

    // slave register implementation
    assign slv_reg_wren = axi_wready && S_AXI_WVALID && axi_awready && S_AXI_AWVALID;
    assign slv_reg_rden = axi_arready & S_AXI_ARVALID & ~axi_rvalid;

    always @( posedge S_AXI_ACLK ) begin
      if ( S_AXI_ARESETN == 1'b0 )
        begin
          slv_reg0 <= 0;
          slv_reg1 <= 32'h1;     // default value
          slv_reg2 <= 0;
          slv_reg5 <= 0;
          slv_reg6 <= 'd144;
          slv_reg7 <= 0;
          slv_reg8 <= 0;
          slv_reg9 <= 0;
          slv_reg10 <= 0;
        end 
      else begin
        if (slv_reg_wren)
          begin
            case ( axi_awaddr[ADDR_LSB+OPT_MEM_ADDR_BITS:ADDR_LSB] )
              3'h0:
                for ( byte_index = 0; byte_index <= (C_S_AXI_DATA_WIDTH/8)-1; byte_index = byte_index+1 )
                  if ( S_AXI_WSTRB[byte_index] == 1 ) begin
                    slv_reg0[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                  end  
              3'h1:
                for ( byte_index = 0; byte_index <= (C_S_AXI_DATA_WIDTH/8)-1; byte_index = byte_index+1 )
                  if ( S_AXI_WSTRB[byte_index] == 1 ) begin
                    slv_reg1[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                  end  
              3'h2:
                for ( byte_index = 0; byte_index <= (C_S_AXI_DATA_WIDTH/8)-1; byte_index = byte_index+1 )
                  if ( S_AXI_WSTRB[byte_index] == 1 ) begin
                    slv_reg2[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                  end  
              3'h5:
                for ( byte_index = 0; byte_index <= (C_S_AXI_DATA_WIDTH/8)-1; byte_index = byte_index+1 )
                  if ( S_AXI_WSTRB[byte_index] == 1 ) begin
                    slv_reg5[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                  end  
              3'h6:
                for ( byte_index = 0; byte_index <= (C_S_AXI_DATA_WIDTH/8)-1; byte_index = byte_index+1 )
                  if ( S_AXI_WSTRB[byte_index] == 1 ) begin
                    slv_reg6[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                  end  
              3'h7:
                for ( byte_index = 0; byte_index <= (C_S_AXI_DATA_WIDTH/8)-1; byte_index = byte_index+1 )
                  if ( S_AXI_WSTRB[byte_index] == 1 ) begin
                    slv_reg7[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                  end  
              3'h8:
                for ( byte_index = 0; byte_index <= (C_S_AXI_DATA_WIDTH/8)-1; byte_index = byte_index+1 )
                  if ( S_AXI_WSTRB[byte_index] == 1 ) begin
                    slv_reg8[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                  end  
              3'h9:
                for ( byte_index = 0; byte_index <= (C_S_AXI_DATA_WIDTH/8)-1; byte_index = byte_index+1 )
                  if ( S_AXI_WSTRB[byte_index] == 1 ) begin
                    slv_reg9[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                  end  
              3'ha:
                for ( byte_index = 0; byte_index <= (C_S_AXI_DATA_WIDTH/8)-1; byte_index = byte_index+1 )
                  if ( S_AXI_WSTRB[byte_index] == 1 ) begin
                    slv_reg10[(byte_index*8) +: 8] <= S_AXI_WDATA[(byte_index*8) +: 8];
                  end  
              default : begin
                          slv_reg0 <= slv_reg0;
                          slv_reg1 <= slv_reg1;
                          slv_reg2 <= slv_reg2;
                          slv_reg5 <= slv_reg5;
                          slv_reg6 <= slv_reg6;
                          slv_reg7 <= slv_reg7;
                          slv_reg8 <= slv_reg8;
                          slv_reg9 <= slv_reg9;
                          slv_reg10 <= slv_reg10;
                        end
            endcase
          end else begin
            if(slv_reg7[8]) slv_reg7 <= 'b0;
          end
      end
    end    

    assign slv_reg3 = sys_cmd_ready;
    assign slv_reg4 = SYSCLK_FREQ;

    always @(*) begin
        // Address decoding for reading registers
        case ( axi_araddr[ADDR_LSB+OPT_MEM_ADDR_BITS:ADDR_LSB] )
            3'h0   : reg_data_out <= slv_reg0;
            3'h1   : reg_data_out <= slv_reg1;
            3'h2   : reg_data_out <= slv_reg2;
            3'h3   : reg_data_out <= slv_reg3;
            3'h4   : reg_data_out <= slv_reg4;
            3'h5   : reg_data_out <= slv_reg5;
            3'h6   : reg_data_out <= slv_reg6;
            3'h7   : reg_data_out <= slv_reg7;
            3'h8   : reg_data_out <= slv_reg8;
            3'h9   : reg_data_out <= slv_reg9;
            3'ha   : reg_data_out <= slv_reg10;
            default : reg_data_out <= 0;
        endcase
    end    

    // Output register or memory read data
    always @( posedge S_AXI_ACLK ) begin
        if ( S_AXI_ARESETN == 1'b0 )
            axi_rdata  <= 0;
        else begin    
            if (slv_reg_rden) begin
              axi_rdata <= reg_data_out;     // register read data
            end   
        end
    end    

    assign fwr_en  = 1'b0;

    // debug signal
    wire  wfifo_flush_unsync;
    wire  rfifo_flush_unsync;

    assign sw_rst       = slv_reg2[1];
    assign wfifo_flush_unsync  = slv_reg_wren && (axi_awaddr == 5'h8) && S_AXI_WDATA[2];
    assign rfifo_flush_unsync  = slv_reg_wren && (axi_awaddr == 5'h8) && S_AXI_WDATA[3];

    sync_pu u_wfifo_flush  (.tx_clk(S_AXI_ACLK), .rx_clk(sys_clk), .rst_n(S_AXI_ARESETN), .din(wfifo_flush_unsync), .dout(wfifo_flush) );
    sync_pu u_rfifo_flush  (.tx_clk(S_AXI_ACLK), .rx_clk(sys_clk), .rst_n(S_AXI_ARESETN), .din(rfifo_flush_unsync), .dout(rfifo_flush) );


//addr len cmd
wire                                    axi_cmd_vld                ;
wire                   [  95:0]         fifo_wrdata                ;
reg                                     cmdrd_flag                 ;
wire                                    fifo_rden                  ;
reg                                     fifo_rddata_vld            ;
wire                                    fifo_empty                 ;
wire                   [  95:0]         fifo_dout                  ;
wire                   [   3:0]         rd_data_count              ;
wire                   [   3:0]         wr_data_count              ;

assign axi_cmd_vld = slv_reg7[8];
assign fifo_wrdata = {slv_reg7,slv_reg6,slv_reg5};

async_fifo_96bit_16 u_cmd_fifo (
  .rst(~S_AXI_ARESETN),                      // input wire rst
  .wr_clk(S_AXI_ACLK),                // input wire wr_clk
  .rd_clk(sys_clk),                // input wire rd_clk
  .din(fifo_wrdata),                      // input wire [95 : 0] din
  .wr_en(axi_cmd_vld),                  // input wire wr_en
  .rd_en(fifo_rden),                  // input wire rd_en
  .dout(fifo_dout),                    // output wire [95 : 0] dout
  .full(),                    // output wire full
  .empty(fifo_empty),                  // output wire empty
  .rd_data_count(rd_data_count),  // output wire [3 : 0] rd_data_count
  .wr_data_count(wr_data_count)  // output wire [3 : 0] wr_data_count
);

always @ (posedge sys_clk or negedge sys_rstn)begin
  if(!sys_rstn)
    cmdrd_flag <= 1'd0;
  else if(ack_interrupt)
    cmdrd_flag <= 1'd0;
  else if(sys_cmd_ready && !fifo_empty)
    cmdrd_flag <= 1'd1;
end

edge_detect u_cmdrd_flag_edge    ( .clk(sys_clk), .rst_n(sys_rstn), .din(cmdrd_flag   ), .pos_edge(fifo_rden  ), .neg_edge() );

always @ (posedge sys_clk or negedge sys_rstn)begin
  if(!sys_rstn)begin
    sys_cmd_vld <= 'b0;
    fifo_rddata_vld <= 'b0;
  end else begin
    fifo_rddata_vld <= fifo_rden;
    sys_cmd_vld <= fifo_rddata_vld;
  end
end

always @ (posedge sys_clk)begin
  if(fifo_rddata_vld)begin
    sys_cmd     <= fifo_dout[71:64];
    sys_len     <= fifo_dout[60:32];
    sys_addr    <= fifo_dout[28:0];
  end 
end

endmodule