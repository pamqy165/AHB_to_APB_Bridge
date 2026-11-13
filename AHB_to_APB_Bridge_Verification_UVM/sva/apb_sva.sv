`ifndef GUARD_APB_SVA__SV
`define GUARD_APB_SVA__SV

`include "uvm_macros.svh"

interface apb_sva
  import uvm_pkg::*;
  import definitions_pkg::*;
#(
  parameter int MAX_WAIT = TIMEOUT_CYCLES + 16   // max PREADY low cycles (> wait_state_max_test = TIMEOUT_CYCLES-10)
)(
  input logic                   PCLK,
  input logic                   PRESETn,
  input logic [SLAVE_ABITS-1:0] PADDR,
  input logic [2:0]             PPROT,
  input logic                   PSEL,
  input logic                   PENABLE,
  input logic                   PWRITE,
  input logic [DATA_WIDTH-1:0]  PWDATA,
  input logic [STRB_WIDTH-1:0]  PSTRB,
  input logic                   PREADY,
  input logic                   PSLVERR,
  input logic [DATA_WIDTH-1:0]  PRDATA
);

  default clocking cb @(posedge PCLK); endclocking
  default disable iff (!PRESETn);

  // --------------------------------------------------------------------------
  // Master (bridge) checks
  // --------------------------------------------------------------------------
  a_apb_m_known : assert property (!$isunknown({PSEL,PENABLE}))
    else `uvm_error("APB_SVA", "PSEL/PENABLE is X/Z");

  // PENABLE is shared by all slaves while PSEL is per slave, so "PENABLE |-> PSEL" cannot be checked here.
  // It is checked in bridge_sva (a_br_penable_psel) on the whole PSEL vector.

  a_apb_m_setup_access : assert property ((PSEL && !PENABLE) |=> (PSEL && PENABLE))
    else `uvm_error("APB_SVA", "ACCESS phase does not follow SETUP phase");

  a_apb_m_hold_access : assert property ((PSEL && PENABLE && !PREADY) |=> (PSEL && PENABLE))
    else `uvm_error("APB_SVA", "PSEL/PENABLE dropped before PREADY");

  a_apb_m_ctrl_known : assert property (PSEL |-> !$isunknown({PADDR,PWRITE,PPROT,PSTRB}))
    else `uvm_error("APB_SVA", "Address/control is X/Z");

  a_apb_m_wdata_known : assert property ((PSEL && PWRITE) |-> !$isunknown(PWDATA))
    else `uvm_error("APB_SVA", "PWDATA is X/Z in a write");

  a_apb_m_ctrl_stable : assert property ((PSEL && !(PENABLE && PREADY)) |=> $stable({PADDR,PWRITE,PPROT}))
    else `uvm_error("APB_SVA", "PADDR/PWRITE/PPROT changed during the transfer");

  a_apb_m_wdata_stable : assert property ((PSEL && PWRITE && !(PENABLE && PREADY)) |=> $stable({PWDATA,PSTRB}))
    else `uvm_error("APB_SVA", "PWDATA/PSTRB changed during the transfer");

  a_apb_m_pstrb_read : assert property ((PSEL && !PWRITE) |-> (PSTRB == '0))
    else `uvm_error("APB_SVA", $sformatf("PSTRB must be 0 in a read (got %04b)", PSTRB));

  /** This bridge always generates at least one byte strobe for a write */
  a_apb_m_pstrb_write : assert property ((PSEL && PWRITE) |-> (PSTRB != '0))
    else `uvm_error("APB_SVA", "PSTRB is 0 in a write");

  // --------------------------------------------------------------------------
  // Slave (apb_agent) checks
  // --------------------------------------------------------------------------
  a_apb_s_ready_bound : assert property ($rose(PSEL && PENABLE) |-> ##[0:MAX_WAIT] PREADY)
    else `uvm_error("APB_SVA", $sformatf("PREADY is low for more than %0d cycles", MAX_WAIT));

  a_apb_s_ready_access : assert property (PREADY |-> (PSEL && PENABLE))
    else `uvm_error("APB_SVA", "PREADY is high outside the ACCESS phase");

  a_apb_s_err_ready : assert property (PSLVERR |-> (PSEL && PENABLE && PREADY))
    else `uvm_error("APB_SVA", "PSLVERR is high outside the last cycle of a transfer");

  a_apb_s_resp_known : assert property ((PSEL && PENABLE && PREADY) |-> !$isunknown(PSLVERR))
    else `uvm_error("APB_SVA", "PSLVERR is X/Z");

  a_apb_s_rdata_known : assert property ((PSEL && PENABLE && PREADY && !PWRITE) |-> !$isunknown(PRDATA))
    else `uvm_error("APB_SVA", "PRDATA is X/Z in a read");

  // --------------------------------------------------------------------------
  // Cover
  // --------------------------------------------------------------------------
  c_apb_write   : cover property (PSEL && PENABLE && PREADY && PWRITE);
  c_apb_read    : cover property (PSEL && PENABLE && PREADY && !PWRITE);
  c_apb_error   : cover property (PSEL && PENABLE && PREADY && PSLVERR);
  c_apb_wait_1  : cover property (PSEL && PENABLE && !PREADY);
  c_apb_wait_3  : cover property ((PSEL && PENABLE && !PREADY)[*3]);

endinterface: apb_sva

bind apb_if apb_sva u_apb_sva (.*);

`endif
