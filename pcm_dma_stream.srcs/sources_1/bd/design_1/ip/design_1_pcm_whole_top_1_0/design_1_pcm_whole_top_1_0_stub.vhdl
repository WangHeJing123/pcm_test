-- Copyright 1986-2018 Xilinx, Inc. All Rights Reserved.
-- --------------------------------------------------------------------------------
-- Tool Version: Vivado v.2018.3 (win64) Build 2405991 Thu Dec  6 23:38:27 MST 2018
-- Date        : Wed Mar 25 15:01:49 2026
-- Host        : whj running 64-bit major release  (build 9200)
-- Command     : write_vhdl -force -mode synth_stub
--               D:/FPAG_project/PCM_controller/pcm_dma_stream_fyhu/pcm_dma_stream_fyhu/pcm_dma_stream.srcs/sources_1/bd/design_1/ip/design_1_pcm_whole_top_1_0/design_1_pcm_whole_top_1_0_stub.vhdl
-- Design      : design_1_pcm_whole_top_1_0
-- Purpose     : Stub declaration of top-level module interface
-- Device      : xczu19eg-ffvc1760-2-i
-- --------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity design_1_pcm_whole_top_1_0 is
  Port ( 
    clk_in1_p : in STD_LOGIC;
    clk_in1_n : in STD_LOGIC;
    pl_rstn : in STD_LOGIC;
    axi_clk : in STD_LOGIC;
    ack_interrupt : out STD_LOGIC;
    axi_rx_tdata : in STD_LOGIC_VECTOR ( 63 downto 0 );
    axi_rx_tkeep : in STD_LOGIC_VECTOR ( 7 downto 0 );
    axi_rx_tlast : in STD_LOGIC;
    axi_rx_tready : out STD_LOGIC;
    axi_rx_tvalid : in STD_LOGIC;
    axi_tx_tdata : out STD_LOGIC_VECTOR ( 63 downto 0 );
    axi_tx_tkeep : out STD_LOGIC_VECTOR ( 7 downto 0 );
    axi_tx_tlast : out STD_LOGIC;
    axi_tx_tready : in STD_LOGIC;
    axi_tx_tvalid : out STD_LOGIC;
    axil0_awaddr : in STD_LOGIC_VECTOR ( 4 downto 0 );
    axil0_awprot : in STD_LOGIC_VECTOR ( 2 downto 0 );
    axil0_awvalid : in STD_LOGIC;
    axil0_awready : out STD_LOGIC;
    axil0_wdata : in STD_LOGIC_VECTOR ( 31 downto 0 );
    axil0_wstrb : in STD_LOGIC_VECTOR ( 3 downto 0 );
    axil0_wvalid : in STD_LOGIC;
    axil0_wready : out STD_LOGIC;
    axil0_bresp : out STD_LOGIC_VECTOR ( 1 downto 0 );
    axil0_bvalid : out STD_LOGIC;
    axil0_bready : in STD_LOGIC;
    axil0_araddr : in STD_LOGIC_VECTOR ( 4 downto 0 );
    axil0_arprot : in STD_LOGIC_VECTOR ( 2 downto 0 );
    axil0_arvalid : in STD_LOGIC;
    axil0_arready : out STD_LOGIC;
    axil0_rdata : out STD_LOGIC_VECTOR ( 31 downto 0 );
    axil0_rresp : out STD_LOGIC_VECTOR ( 1 downto 0 );
    axil0_rvalid : out STD_LOGIC;
    axil0_rready : in STD_LOGIC;
    VPSH_EN : out STD_LOGIC;
    VPH_EN : out STD_LOGIC;
    VNH_EN : out STD_LOGIC;
    ALERT_N : in STD_LOGIC;
    PCM_RESET : out STD_LOGIC;
    PCM_ODT : out STD_LOGIC;
    PCM_WAKE : out STD_LOGIC;
    CKE_0 : out STD_LOGIC;
    CK_t_0 : out STD_LOGIC;
    CK_c_0 : out STD_LOGIC;
    CA_0 : out STD_LOGIC_VECTOR ( 5 downto 0 );
    CS_n_0 : out STD_LOGIC_VECTOR ( 0 to 0 );
    DQ_0 : inout STD_LOGIC_VECTOR ( 7 downto 0 );
    DQS_T_0 : inout STD_LOGIC_VECTOR ( 0 to 0 );
    DQS_C_0 : inout STD_LOGIC_VECTOR ( 0 to 0 );
    DBI_DM_n_0 : inout STD_LOGIC
  );

end design_1_pcm_whole_top_1_0;

architecture stub of design_1_pcm_whole_top_1_0 is
attribute syn_black_box : boolean;
attribute black_box_pad_pin : string;
attribute syn_black_box of stub : architecture is true;
attribute black_box_pad_pin of stub : architecture is "clk_in1_p,clk_in1_n,pl_rstn,axi_clk,ack_interrupt,axi_rx_tdata[63:0],axi_rx_tkeep[7:0],axi_rx_tlast,axi_rx_tready,axi_rx_tvalid,axi_tx_tdata[63:0],axi_tx_tkeep[7:0],axi_tx_tlast,axi_tx_tready,axi_tx_tvalid,axil0_awaddr[4:0],axil0_awprot[2:0],axil0_awvalid,axil0_awready,axil0_wdata[31:0],axil0_wstrb[3:0],axil0_wvalid,axil0_wready,axil0_bresp[1:0],axil0_bvalid,axil0_bready,axil0_araddr[4:0],axil0_arprot[2:0],axil0_arvalid,axil0_arready,axil0_rdata[31:0],axil0_rresp[1:0],axil0_rvalid,axil0_rready,VPSH_EN,VPH_EN,VNH_EN,ALERT_N,PCM_RESET,PCM_ODT,PCM_WAKE,CKE_0,CK_t_0,CK_c_0,CA_0[5:0],CS_n_0[0:0],DQ_0[7:0],DQS_T_0[0:0],DQS_C_0[0:0],DBI_DM_n_0";
attribute X_CORE_INFO : string;
attribute X_CORE_INFO of stub : architecture is "pcm_whole_top,Vivado 2018.3";
begin
end;
