// Copyright 1986-2018 Xilinx, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2018.3 (win64) Build 2405991 Thu Dec  6 23:38:27 MST 2018
// Date        : Wed Mar 25 15:01:49 2026
// Host        : whj running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode synth_stub
//               D:/FPAG_project/PCM_controller/pcm_dma_stream_fyhu/pcm_dma_stream_fyhu/pcm_dma_stream.srcs/sources_1/bd/design_1/ip/design_1_pcm_whole_top_1_0/design_1_pcm_whole_top_1_0_stub.v
// Design      : design_1_pcm_whole_top_1_0
// Purpose     : Stub declaration of top-level module interface
// Device      : xczu19eg-ffvc1760-2-i
// --------------------------------------------------------------------------------

// This empty module with port declaration file causes synthesis tools to infer a black box for IP.
// The synthesis directives are for Synopsys Synplify support to prevent IO buffer insertion.
// Please paste the declaration into a Verilog source file or add the file as an additional source.
(* X_CORE_INFO = "pcm_whole_top,Vivado 2018.3" *)
module design_1_pcm_whole_top_1_0(clk_in1_p, clk_in1_n, pl_rstn, axi_clk, 
  ack_interrupt, axi_rx_tdata, axi_rx_tkeep, axi_rx_tlast, axi_rx_tready, axi_rx_tvalid, 
  axi_tx_tdata, axi_tx_tkeep, axi_tx_tlast, axi_tx_tready, axi_tx_tvalid, axil0_awaddr, 
  axil0_awprot, axil0_awvalid, axil0_awready, axil0_wdata, axil0_wstrb, axil0_wvalid, 
  axil0_wready, axil0_bresp, axil0_bvalid, axil0_bready, axil0_araddr, axil0_arprot, 
  axil0_arvalid, axil0_arready, axil0_rdata, axil0_rresp, axil0_rvalid, axil0_rready, VPSH_EN, 
  VPH_EN, VNH_EN, ALERT_N, PCM_RESET, PCM_ODT, PCM_WAKE, CKE_0, CK_t_0, CK_c_0, CA_0, CS_n_0, DQ_0, 
  DQS_T_0, DQS_C_0, DBI_DM_n_0)
/* synthesis syn_black_box black_box_pad_pin="clk_in1_p,clk_in1_n,pl_rstn,axi_clk,ack_interrupt,axi_rx_tdata[63:0],axi_rx_tkeep[7:0],axi_rx_tlast,axi_rx_tready,axi_rx_tvalid,axi_tx_tdata[63:0],axi_tx_tkeep[7:0],axi_tx_tlast,axi_tx_tready,axi_tx_tvalid,axil0_awaddr[4:0],axil0_awprot[2:0],axil0_awvalid,axil0_awready,axil0_wdata[31:0],axil0_wstrb[3:0],axil0_wvalid,axil0_wready,axil0_bresp[1:0],axil0_bvalid,axil0_bready,axil0_araddr[4:0],axil0_arprot[2:0],axil0_arvalid,axil0_arready,axil0_rdata[31:0],axil0_rresp[1:0],axil0_rvalid,axil0_rready,VPSH_EN,VPH_EN,VNH_EN,ALERT_N,PCM_RESET,PCM_ODT,PCM_WAKE,CKE_0,CK_t_0,CK_c_0,CA_0[5:0],CS_n_0[0:0],DQ_0[7:0],DQS_T_0[0:0],DQS_C_0[0:0],DBI_DM_n_0" */;
  input clk_in1_p;
  input clk_in1_n;
  input pl_rstn;
  input axi_clk;
  output ack_interrupt;
  input [63:0]axi_rx_tdata;
  input [7:0]axi_rx_tkeep;
  input axi_rx_tlast;
  output axi_rx_tready;
  input axi_rx_tvalid;
  output [63:0]axi_tx_tdata;
  output [7:0]axi_tx_tkeep;
  output axi_tx_tlast;
  input axi_tx_tready;
  output axi_tx_tvalid;
  input [4:0]axil0_awaddr;
  input [2:0]axil0_awprot;
  input axil0_awvalid;
  output axil0_awready;
  input [31:0]axil0_wdata;
  input [3:0]axil0_wstrb;
  input axil0_wvalid;
  output axil0_wready;
  output [1:0]axil0_bresp;
  output axil0_bvalid;
  input axil0_bready;
  input [4:0]axil0_araddr;
  input [2:0]axil0_arprot;
  input axil0_arvalid;
  output axil0_arready;
  output [31:0]axil0_rdata;
  output [1:0]axil0_rresp;
  output axil0_rvalid;
  input axil0_rready;
  output VPSH_EN;
  output VPH_EN;
  output VNH_EN;
  input ALERT_N;
  output PCM_RESET;
  output PCM_ODT;
  output PCM_WAKE;
  output CKE_0;
  output CK_t_0;
  output CK_c_0;
  output [5:0]CA_0;
  output [0:0]CS_n_0;
  inout [7:0]DQ_0;
  inout [0:0]DQS_T_0;
  inout [0:0]DQS_C_0;
  inout DBI_DM_n_0;
endmodule
