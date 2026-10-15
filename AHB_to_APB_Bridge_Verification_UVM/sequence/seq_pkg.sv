//=============================================================================
// Project       : AHB-Lite to APB4 Bridge Verification
//=============================================================================
// Filename      : seq_pkg.sv
// Author        : (your name)
// Date          : 15-Oct-2026
//=============================================================================
// Description   : AHB sequences. Compile order: definitions_pkg, ahb_pkg,
//                 apb_pkg, env_pkg, seq_pkg
//=============================================================================
`ifndef GUARD_SEQ_PACKAGE__SV
`define GUARD_SEQ_PACKAGE__SV

`include "uvm_macros.svh"

package seq_pkg;
  import uvm_pkg::*;
  import definitions_pkg::*;
  import ahb_pkg::*;
  import apb_pkg::*;
  import env_pkg::*;

  `include "ahb_base_seq.sv"
  `include "ahb_smoke_seq.sv"
  `include "ahb_all_slaves_seq.sv"
  `include "ahb_size_seq.sv"
  `include "ahb_unmapped_seq.sv"
  `include "ahb_slverr_seq.sv"
  `include "ahb_b2b_seq.sv"
  `include "ahb_burst_seq.sv"
  `include "ahb_random_seq.sv"

endpackage: seq_pkg

`endif
