//=============================================================================
// Project       : AHB-Lite to APB4 Bridge Verification
//=============================================================================
// Filename      : test_pkg.sv
// Author        : (your name)
// Date          : 15-Oct-2026
//=============================================================================
// Description   : Tests. Compile order: definitions_pkg, ahb_pkg, apb_pkg,
//                 env_pkg, seq_pkg, test_pkg
//=============================================================================
`ifndef GUARD_TEST_PACKAGE__SV
`define GUARD_TEST_PACKAGE__SV

`include "uvm_macros.svh"

package test_pkg;
  import uvm_pkg::*;
  import definitions_pkg::*;
  import ahb_pkg::*;
  import apb_pkg::*;
  import env_pkg::*;
  import seq_pkg::*;

  `include "base_test.sv"
  `include "smoke_test.sv"
  `include "all_slaves_test.sv"
  `include "size_test.sv"
  `include "unmapped_test.sv"
  `include "slverr_test.sv"
  `include "b2b_test.sv"
  `include "no_b2b_test.sv"
  `include "burst_test.sv"
  `include "wait_state_test.sv"
  `include "random_test.sv"

endpackage: test_pkg

`endif
