 // company name: SCMI
// author: wu minglei
// project: pcm_ctrl
// date: 2025-04-18
// version: 1.0
// description: use to store common parameters and define
// --------------------------------------------------------------------------
// version  |    data     | description
// --------------------------------------------------------------------------
// 1.0      | 2025-04-18  | first version
// --------------------------------------------------------------------------
 
 // protocol command truth table begin
 parameter SELID_CMD     = 6'b000011;
 parameter SETID_CMD     = 6'b000100;
 parameter DSME_CMD      = 6'b000111;
 parameter STBE_CMD      = 6'b001000;
 parameter ZQCS_CMD      = 6'b001001;
 parameter ZQCL_CMD      = 6'b001010;
 parameter MRS_CMD       = 6'b001100;
 parameter MRR_CMD       = 6'b010000;
 parameter NWR_CMD       = 6'b011000;
 parameter VWR_CMD       = 6'b011011;
 parameter BWR_CMD       = 6'b011010;
 parameter RFW_CMD       = 6'b011100;
 parameter NRD_CMD       = 6'b010111;
 parameter VRD_CMD       = 6'b010001;
 parameter BRD_CMD       = 6'b010110;
 parameter DRR_CMD       = 6'b000101;
 parameter CSTE_CMD      = 48'h8208_2082_0820;
 parameter CSTX_CMD      = 48'h8618_6186_1861;
 parameter CATE_CMD      = 48'h8a28_a28a_28a2;
 parameter CATX_CMD      = 48'h8e38_e383_38e3;
 parameter INVALID_CMD   = 48'hffff_ffff_ffff;
 //protocol command truth table end

 // uart unpack cmd truth table begin
 parameter READ_ARRAY    = 4'b0000;
 parameter WRITE_ARRAY   = 4'b0001;
 parameter READ_REG      = 4'b0010;
 parameter WRITE_REG     = 4'b0011;
 // uart unpack cmd truth table end