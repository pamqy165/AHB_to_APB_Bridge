//=============================================================================
// Project       : AHB-Lite to APB4 Bridge Verification
//=============================================================================
// Filename      : apb_define.sv
// Author        : (your name)
// Date          : 15-Oct-2026
//=============================================================================
// Description   : Define can override by environment
//                 NOTE: must match SLAVE_ABITS / DATA_WIDTH in definitions_pkg
//=============================================================================
`ifndef GUARD_APB_DEFINE__SV
`define GUARD_APB_DEFINE__SV

  `ifndef APB_ADDR_WIDTH
     `define APB_ADDR_WIDTH   12
  `endif
  `ifndef APB_DATA_WIDTH
     `define APB_DATA_WIDTH   32
  `endif

`endif
