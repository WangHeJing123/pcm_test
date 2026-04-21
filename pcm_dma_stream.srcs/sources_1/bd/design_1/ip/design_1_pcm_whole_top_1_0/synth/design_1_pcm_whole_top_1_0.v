// (c) Copyright 1995-2026 Xilinx, Inc. All rights reserved.
// 
// This file contains confidential and proprietary information
// of Xilinx, Inc. and is protected under U.S. and
// international copyright and other intellectual property
// laws.
// 
// DISCLAIMER
// This disclaimer is not a license and does not grant any
// rights to the materials distributed herewith. Except as
// otherwise provided in a valid license issued to you by
// Xilinx, and to the maximum extent permitted by applicable
// law: (1) THESE MATERIALS ARE MADE AVAILABLE "AS IS" AND
// WITH ALL FAULTS, AND XILINX HEREBY DISCLAIMS ALL WARRANTIES
// AND CONDITIONS, EXPRESS, IMPLIED, OR STATUTORY, INCLUDING
// BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY, NON-
// INFRINGEMENT, OR FITNESS FOR ANY PARTICULAR PURPOSE; and
// (2) Xilinx shall not be liable (whether in contract or tort,
// including negligence, or under any other theory of
// liability) for any loss or damage of any kind or nature
// related to, arising under or in connection with these
// materials, including for any direct, or any indirect,
// special, incidental, or consequential loss or damage
// (including loss of data, profits, goodwill, or any type of
// loss or damage suffered as a result of any action brought
// by a third party) even if such damage or loss was
// reasonably foreseeable or Xilinx had been advised of the
// possibility of the same.
// 
// CRITICAL APPLICATIONS
// Xilinx products are not designed or intended to be fail-
// safe, or for use in any application requiring fail-safe
// performance, such as life-support or safety devices or
// systems, Class III medical devices, nuclear facilities,
// applications related to the deployment of airbags, or any
// other applications that could lead to death, personal
// injury, or severe property or environmental damage
// (individually and collectively, "Critical
// Applications"). Customer assumes the sole risk and
// liability of any use of Xilinx products in Critical
// Applications, subject only to applicable laws and
// regulations governing limitations on product liability.
// 
// THIS COPYRIGHT NOTICE AND DISCLAIMER MUST BE RETAINED AS
// PART OF THIS FILE AT ALL TIMES.
// 
// DO NOT MODIFY THIS FILE.


// IP VLNV: xilinx.com:user:pcm_whole_top:1.0
// IP Revision: 19

(* X_CORE_INFO = "pcm_whole_top,Vivado 2018.3" *)
(* CHECK_LICENSE_TYPE = "design_1_pcm_whole_top_1_0,pcm_whole_top,{}" *)
(* CORE_GENERATION_INFO = "design_1_pcm_whole_top_1_0,pcm_whole_top,{x_ipProduct=Vivado 2018.3,x_ipVendor=xilinx.com,x_ipLibrary=user,x_ipName=pcm_whole_top,x_ipVersion=1.0,x_ipCoreRevision=19,x_ipLanguage=VERILOG,x_ipSimLanguage=MIXED,DATA_WIDTH=64,DQS_WIDTH=8,SYSCLK_FREQ=37500000,AXIL_DATA_WIDTH=32,AXIL_ADDR_WIDTH=5}" *)
(* IP_DEFINITION_SOURCE = "package_project" *)
(* DowngradeIPIdentifiedWarnings = "yes" *)
module design_1_pcm_whole_top_1_0 (
  clk_in1_p,
  clk_in1_n,
  pl_rstn,
  axi_clk,
  ack_interrupt,
  axi_rx_tdata,
  axi_rx_tkeep,
  axi_rx_tlast,
  axi_rx_tready,
  axi_rx_tvalid,
  axi_tx_tdata,
  axi_tx_tkeep,
  axi_tx_tlast,
  axi_tx_tready,
  axi_tx_tvalid,
  axil0_awaddr,
  axil0_awprot,
  axil0_awvalid,
  axil0_awready,
  axil0_wdata,
  axil0_wstrb,
  axil0_wvalid,
  axil0_wready,
  axil0_bresp,
  axil0_bvalid,
  axil0_bready,
  axil0_araddr,
  axil0_arprot,
  axil0_arvalid,
  axil0_arready,
  axil0_rdata,
  axil0_rresp,
  axil0_rvalid,
  axil0_rready,
  VPSH_EN,
  VPH_EN,
  VNH_EN,
  ALERT_N,
  PCM_RESET,
  PCM_ODT,
  PCM_WAKE,
  CKE_0,
  CK_t_0,
  CK_c_0,
  CA_0,
  CS_n_0,
  DQ_0,
  DQS_T_0,
  DQS_C_0,
  DBI_DM_n_0
);

input wire clk_in1_p;
input wire clk_in1_n;
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME pl_rstn, POLARITY ACTIVE_LOW, INSERT_VIP 0" *)
(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 pl_rstn RST" *)
input wire pl_rstn;
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME axi_clk, ASSOCIATED_BUSIF axi_clk:axil0:axi_tx:axi_rx, FREQ_HZ 105000000, PHASE 0.000, CLK_DOMAIN design_1_zynq_ultra_ps_e_0_0_pl_clk0, INSERT_VIP 0" *)
(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 axi_clk CLK" *)
input wire axi_clk;
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME ack_interrupt, SENSITIVITY EDGE_RISING, PortWidth 1" *)
(* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 ack_interrupt INTERRUPT" *)
output wire ack_interrupt;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 axi_rx TDATA" *)
input wire [63 : 0] axi_rx_tdata;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 axi_rx TKEEP" *)
input wire [7 : 0] axi_rx_tkeep;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 axi_rx TLAST" *)
input wire axi_rx_tlast;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 axi_rx TREADY" *)
output wire axi_rx_tready;
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME axi_rx, TDATA_NUM_BYTES 8, TDEST_WIDTH 0, TID_WIDTH 0, TUSER_WIDTH 0, HAS_TREADY 1, HAS_TSTRB 0, HAS_TKEEP 1, HAS_TLAST 1, FREQ_HZ 105000000, PHASE 0.000, CLK_DOMAIN design_1_zynq_ultra_ps_e_0_0_pl_clk0, LAYERED_METADATA undef, INSERT_VIP 0" *)
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 axi_rx TVALID" *)
input wire axi_rx_tvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 axi_tx TDATA" *)
output wire [63 : 0] axi_tx_tdata;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 axi_tx TKEEP" *)
output wire [7 : 0] axi_tx_tkeep;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 axi_tx TLAST" *)
output wire axi_tx_tlast;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 axi_tx TREADY" *)
input wire axi_tx_tready;
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME axi_tx, TDATA_NUM_BYTES 8, TDEST_WIDTH 0, TID_WIDTH 0, TUSER_WIDTH 0, HAS_TREADY 1, HAS_TSTRB 0, HAS_TKEEP 1, HAS_TLAST 1, FREQ_HZ 105000000, PHASE 0.000, CLK_DOMAIN design_1_zynq_ultra_ps_e_0_0_pl_clk0, LAYERED_METADATA undef, INSERT_VIP 0" *)
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 axi_tx TVALID" *)
output wire axi_tx_tvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 AWADDR" *)
input wire [4 : 0] axil0_awaddr;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 AWPROT" *)
input wire [2 : 0] axil0_awprot;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 AWVALID" *)
input wire axil0_awvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 AWREADY" *)
output wire axil0_awready;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 WDATA" *)
input wire [31 : 0] axil0_wdata;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 WSTRB" *)
input wire [3 : 0] axil0_wstrb;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 WVALID" *)
input wire axil0_wvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 WREADY" *)
output wire axil0_wready;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 BRESP" *)
output wire [1 : 0] axil0_bresp;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 BVALID" *)
output wire axil0_bvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 BREADY" *)
input wire axil0_bready;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 ARADDR" *)
input wire [4 : 0] axil0_araddr;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 ARPROT" *)
input wire [2 : 0] axil0_arprot;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 ARVALID" *)
input wire axil0_arvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 ARREADY" *)
output wire axil0_arready;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 RDATA" *)
output wire [31 : 0] axil0_rdata;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 RRESP" *)
output wire [1 : 0] axil0_rresp;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 RVALID" *)
output wire axil0_rvalid;
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME axil0, DATA_WIDTH 32, PROTOCOL AXI4LITE, FREQ_HZ 105000000, ID_WIDTH 0, ADDR_WIDTH 5, AWUSER_WIDTH 0, ARUSER_WIDTH 0, WUSER_WIDTH 0, RUSER_WIDTH 0, BUSER_WIDTH 0, READ_WRITE_MODE READ_WRITE, HAS_BURST 0, HAS_LOCK 0, HAS_PROT 1, HAS_CACHE 0, HAS_QOS 0, HAS_REGION 0, HAS_WSTRB 1, HAS_BRESP 1, HAS_RRESP 1, SUPPORTS_NARROW_BURST 0, NUM_READ_OUTSTANDING 1, NUM_WRITE_OUTSTANDING 1, MAX_BURST_LENGTH 1, PHASE 0.000, CLK_DOMAIN design_1_zynq_ultra_ps_e_0_0_pl_clk0, NUM_READ_THREADS 1, N\
UM_WRITE_THREADS 1, RUSER_BITS_PER_BYTE 0, WUSER_BITS_PER_BYTE 0, INSERT_VIP 0" *)
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 axil0 RREADY" *)
input wire axil0_rready;
output wire VPSH_EN;
output wire VPH_EN;
output wire VNH_EN;
input wire ALERT_N;
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME PCM_RESET, POLARITY ACTIVE_LOW, INSERT_VIP 0" *)
(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 PCM_RESET RST" *)
output wire PCM_RESET;
output wire PCM_ODT;
output wire PCM_WAKE;
output wire CKE_0;
output wire CK_t_0;
output wire CK_c_0;
output wire [5 : 0] CA_0;
output wire [0 : 0] CS_n_0;
inout wire [7 : 0] DQ_0;
inout wire [0 : 0] DQS_T_0;
inout wire [0 : 0] DQS_C_0;
inout wire DBI_DM_n_0;

  pcm_whole_top #(
    .DATA_WIDTH(64),
    .DQS_WIDTH(8),
    .SYSCLK_FREQ(37500000),
    .AXIL_DATA_WIDTH(32),
    .AXIL_ADDR_WIDTH(5)
  ) inst (
    .clk_in1_p(clk_in1_p),
    .clk_in1_n(clk_in1_n),
    .pl_rstn(pl_rstn),
    .axi_clk(axi_clk),
    .ack_interrupt(ack_interrupt),
    .axi_rx_tdata(axi_rx_tdata),
    .axi_rx_tkeep(axi_rx_tkeep),
    .axi_rx_tlast(axi_rx_tlast),
    .axi_rx_tready(axi_rx_tready),
    .axi_rx_tvalid(axi_rx_tvalid),
    .axi_tx_tdata(axi_tx_tdata),
    .axi_tx_tkeep(axi_tx_tkeep),
    .axi_tx_tlast(axi_tx_tlast),
    .axi_tx_tready(axi_tx_tready),
    .axi_tx_tvalid(axi_tx_tvalid),
    .axil0_awaddr(axil0_awaddr),
    .axil0_awprot(axil0_awprot),
    .axil0_awvalid(axil0_awvalid),
    .axil0_awready(axil0_awready),
    .axil0_wdata(axil0_wdata),
    .axil0_wstrb(axil0_wstrb),
    .axil0_wvalid(axil0_wvalid),
    .axil0_wready(axil0_wready),
    .axil0_bresp(axil0_bresp),
    .axil0_bvalid(axil0_bvalid),
    .axil0_bready(axil0_bready),
    .axil0_araddr(axil0_araddr),
    .axil0_arprot(axil0_arprot),
    .axil0_arvalid(axil0_arvalid),
    .axil0_arready(axil0_arready),
    .axil0_rdata(axil0_rdata),
    .axil0_rresp(axil0_rresp),
    .axil0_rvalid(axil0_rvalid),
    .axil0_rready(axil0_rready),
    .VPSH_EN(VPSH_EN),
    .VPH_EN(VPH_EN),
    .VNH_EN(VNH_EN),
    .ALERT_N(ALERT_N),
    .PCM_RESET(PCM_RESET),
    .PCM_ODT(PCM_ODT),
    .PCM_WAKE(PCM_WAKE),
    .CKE_0(CKE_0),
    .CK_t_0(CK_t_0),
    .CK_c_0(CK_c_0),
    .CA_0(CA_0),
    .CS_n_0(CS_n_0),
    .DQ_0(DQ_0),
    .DQS_T_0(DQS_T_0),
    .DQS_C_0(DQS_C_0),
    .DBI_DM_n_0(DBI_DM_n_0)
  );
endmodule
