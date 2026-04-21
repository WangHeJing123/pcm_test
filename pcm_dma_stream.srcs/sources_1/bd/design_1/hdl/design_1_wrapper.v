//Copyright 1986-2018 Xilinx, Inc. All Rights Reserved.
//--------------------------------------------------------------------------------
//Tool Version: Vivado v.2018.3 (win64) Build 2405991 Thu Dec  6 23:38:27 MST 2018
//Date        : Wed Mar 25 14:59:40 2026
//Host        : whj running 64-bit major release  (build 9200)
//Command     : generate_target design_1_wrapper.bd
//Design      : design_1_wrapper
//Purpose     : IP block netlist
//--------------------------------------------------------------------------------
`timescale 1 ps / 1 ps

module design_1_wrapper
   (ALERT_N,
    CA_0,
    CKE_0,
    CK_c_0,
    CK_t_0,
    CS_n_0,
    DBI_DM_n_0,
    DQS_C_0,
    DQS_T_0,
    DQ_0,
    PCM_ODT,
    PCM_RESET,
    PCM_WAKE,
    VNH_EN,
    VPH_EN,
    VPSH_EN,
    clk_in1_n,
    clk_in1_p,
    uart_rxd);
  input ALERT_N;
  output [5:0]CA_0;
  output CKE_0;
  output CK_c_0;
  output CK_t_0;
  output [0:0]CS_n_0;
  inout DBI_DM_n_0;
  inout [0:0]DQS_C_0;
  inout [0:0]DQS_T_0;
  inout [7:0]DQ_0;
  output PCM_ODT;
  output PCM_RESET;
  output PCM_WAKE;
  output VNH_EN;
  output VPH_EN;
  output VPSH_EN;
  input clk_in1_n;
  input clk_in1_p;
  input uart_rxd;

  wire ALERT_N;
  wire [5:0]CA_0;
  wire CKE_0;
  wire CK_c_0;
  wire CK_t_0;
  wire [0:0]CS_n_0;
  wire DBI_DM_n_0;
  wire [0:0]DQS_C_0;
  wire [0:0]DQS_T_0;
  wire [7:0]DQ_0;
  wire PCM_ODT;
  wire PCM_RESET;
  wire PCM_WAKE;
  wire VNH_EN;
  wire VPH_EN;
  wire VPSH_EN;
  wire clk_in1_n;
  wire clk_in1_p;
  wire uart_rxd;

  design_1 design_1_i
       (.ALERT_N(ALERT_N),
        .CA_0(CA_0),
        .CKE_0(CKE_0),
        .CK_c_0(CK_c_0),
        .CK_t_0(CK_t_0),
        .CS_n_0(CS_n_0),
        .DBI_DM_n_0(DBI_DM_n_0),
        .DQS_C_0(DQS_C_0),
        .DQS_T_0(DQS_T_0),
        .DQ_0(DQ_0),
        .PCM_ODT(PCM_ODT),
        .PCM_RESET(PCM_RESET),
        .PCM_WAKE(PCM_WAKE),
        .VNH_EN(VNH_EN),
        .VPH_EN(VPH_EN),
        .VPSH_EN(VPSH_EN),
        .clk_in1_n(clk_in1_n),
        .clk_in1_p(clk_in1_p),
        .uart_rxd(uart_rxd));
endmodule
