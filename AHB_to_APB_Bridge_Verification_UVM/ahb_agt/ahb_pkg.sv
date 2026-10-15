//=============================================================================
// Project       : AHB-Lite to APB4 Bridge Verification
//=============================================================================
// Filename      : ahb_pkg.sv
// Author        : (your name)
// Date          : 15-Oct-2026
//=============================================================================
// Description   : AHB-Lite master agent package
//                 definitions_pkg must be compiled before this package
//=============================================================================
`ifndef GUARD_AHB_PACKAGE__SV
`define GUARD_AHB_PACKAGE__SV

`include "uvm_macros.svh"

package ahb_pkg;
  import uvm_pkg::*;
  import definitions_pkg::*;

  `include "ahb_define.sv"
  `include "ahb_cfg.sv"
  `include "ahb_transaction.sv"
  `include "ahb_sequencer.sv"
  `include "ahb_driver.sv"
  `include "ahb_monitor.sv"
  `include "ahb_agent.sv"

endpackage: ahb_pkg

`endif
