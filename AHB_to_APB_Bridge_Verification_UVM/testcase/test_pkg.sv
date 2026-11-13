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
  `include "reset_tests.sv"
  `include "write_tests.sv"
  `include "read_tests.sv"
  `include "burst_tests.sv"
  `include "error_tests.sv"
  `include "random_tests.sv"

endpackage: test_pkg

`endif
