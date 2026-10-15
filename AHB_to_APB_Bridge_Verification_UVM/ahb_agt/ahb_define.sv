//=============================================================================
// Project       : AHB-Lite to APB4 Bridge Verification
//=============================================================================
// Filename      : ahb_define.sv
// Author        : (your name)
// Date          : 15-Oct-2026
//=============================================================================
// Description   : Define can override by environment
//                 NOTE: AHB_ADDR_WIDTH / AHB_DATA_WIDTH must match
//                       ADDR_WIDTH / DATA_WIDTH in definitions_pkg
//=============================================================================
`ifndef GUARD_AHB_DEFINE__SV
`define GUARD_AHB_DEFINE__SV

  `ifndef AHB_ADDR_WIDTH
     `define AHB_ADDR_WIDTH   32
  `endif
  `ifndef AHB_DATA_WIDTH
     `define AHB_DATA_WIDTH   32
  `endif

`endif
