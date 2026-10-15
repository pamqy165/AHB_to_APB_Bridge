`ifndef GUARD_ENV_PACKAGE__SV
`define GUARD_ENV_PACKAGE__SV

`include "uvm_macros.svh"

package env_pkg;
  import uvm_pkg::*;
  import definitions_pkg::*;
  import ahb_pkg::*;
  import apb_pkg::*;

  `include "env_cfg.sv"
  `include "scoreboard.sv"
  `include "coverage.sv"
  `include "env.sv"

endpackage: env_pkg

`endif
