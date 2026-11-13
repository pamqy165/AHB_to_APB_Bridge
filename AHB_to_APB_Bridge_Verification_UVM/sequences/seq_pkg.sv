`ifndef GUARD_SEQ_PACKAGE__SV
`define GUARD_SEQ_PACKAGE__SV

`include "uvm_macros.svh"

package seq_pkg;
  import uvm_pkg::*;
  import definitions_pkg::*;
  import ahb_pkg::*;

  `include "ahb_base_sequence.sv"
  `include "ahb_write_sequence.sv"
  `include "ahb_read_sequence.sv"
  `include "ahb_b2b_sequence.sv"
  `include "ahb_invalid_cycle_sequence.sv"
  `include "ahb_random_sequence.sv"

endpackage: seq_pkg

`endif
