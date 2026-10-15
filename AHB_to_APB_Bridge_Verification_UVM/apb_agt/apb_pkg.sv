//=============================================================================
// Project       : AHB-Lite to APB4 Bridge Verification
//=============================================================================
// Filename      : apb_pkg.sv
// Author        : (your name)
// Date          : 15-Oct-2026
//=============================================================================
// Description   : APB4 slave agent package (one agent instance per APB slave)
//                 definitions_pkg must be compiled before this package
//=============================================================================
`ifndef GUARD_APB_PACKAGE__SV
`define GUARD_APB_PACKAGE__SV

`include "uvm_macros.svh"

package apb_pkg;
  import uvm_pkg::*;
  import definitions_pkg::*;

  `include "apb_define.sv"
  `include "apb_cfg.sv"
  `include "apb_transaction.sv"
  `include "apb_sequencer.sv"
  `include "apb_driver.sv"
  `include "apb_monitor.sv"
  `include "apb_agent.sv"

endpackage: apb_pkg

`endif
