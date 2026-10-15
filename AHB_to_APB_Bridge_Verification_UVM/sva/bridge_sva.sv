//=============================================================================
// Project       : AHB-Lite to APB4 Bridge Verification
//=============================================================================
// Filename      : bridge_sva.sv
// Author        : (your name)
// Date          : 15-Oct-2026
//=============================================================================
// Description   : Bridge level checker, bound into bridge_top
//                 AHB transfer -> APB transfer -> AHB response
//=============================================================================
`ifndef GUARD_BRIDGE_SVA__SV
`define GUARD_BRIDGE_SVA__SV

module bridge_sva
  import definitions_pkg::get_slave_idx;
#(
  parameter int ADDR_WIDTH  = 32,
  parameter int DATA_WIDTH  = 32,
  parameter int NUM_SLAVES  = 4,
  parameter int SLAVE_ABITS = 12,
  parameter int MAX_WAIT    = 32
)(
  input logic                              HCLK,
  input logic                              HRESETn,
  input logic                              HSEL,
  input logic [ADDR_WIDTH-1:0]             HADDR,
  input logic [1:0]                        HTRANS,
  input logic                              HWRITE,
  input logic                              HREADY,
  input logic                              HREADYOUT,
  input logic                              HRESP,
  input logic [SLAVE_ABITS-1:0]            PADDR,
  input logic [NUM_SLAVES-1:0]             PSEL,
  input logic                              PENABLE,
  input logic                              PWRITE,
  input logic [NUM_SLAVES-1:0]             PREADY,
  input logic [NUM_SLAVES-1:0]             PSLVERR
);

  default clocking cb @(posedge HCLK); endclocking
  default disable iff (!HRESETn);

  // --------------------------------------------------------------------------
  // Accepted AHB transfer (address phase sampled with HREADY = 1)
  // --------------------------------------------------------------------------
  logic                   acc;
  int                     acc_idx;
  logic                   acc_mapped;
  logic                   acc_unmapped;

  assign acc          = HSEL && HTRANS[1] && HREADY;
  always_comb acc_idx = get_slave_idx(HADDR);
  assign acc_mapped   = acc && (acc_idx >= 0);
  assign acc_unmapped = acc && (acc_idx <  0);

  /** Expected APB transfer of the last accepted mapped transfer */
  logic [NUM_SLAVES-1:0]  exp_sel;
  logic [SLAVE_ABITS-1:0] exp_paddr;
  logic                   exp_write;

  always_ff @(posedge HCLK or negedge HRESETn) begin
    if(!HRESETn) begin
      exp_sel   <= '0;
      exp_paddr <= '0;
      exp_write <= 1'b0;
    end
    else if(acc_mapped) begin
      exp_sel   <= NUM_SLAVES'(1) << acc_idx;
      exp_paddr <= HADDR[SLAVE_ABITS-1:0];
      exp_write <= HWRITE;
    end
  end

  /** Last cycle of an APB transfer */
  logic apb_done;
  logic apb_err;
  assign apb_done = PENABLE && (|(PREADY  & PSEL));
  assign apb_err  = |(PSLVERR & PSEL);

  // --------------------------------------------------------------------------
  // APB side
  // --------------------------------------------------------------------------
  a_br_psel_known : assert property (!$isunknown({PSEL,PENABLE}))
    else $error("[BRIDGE_SVA] PSEL/PENABLE is X/Z");

  a_br_psel_onehot : assert property ($onehot0(PSEL))
    else $error("[BRIDGE_SVA] More than one PSEL: %b", PSEL);

  a_br_penable_psel : assert property (PENABLE |-> (|PSEL))
    else $error("[BRIDGE_SVA] PENABLE without any PSEL");

  /** AHB is stalled during the whole APB transfer */
  a_br_stall : assert property ((|PSEL) |-> !HREADYOUT)
    else $error("[BRIDGE_SVA] HREADYOUT is high during an APB transfer");

  /** SETUP phase must match the accepted AHB transfer */
  a_br_setup_match : assert property (((|PSEL) && !PENABLE) |->
      (PSEL == exp_sel && PADDR == exp_paddr && PWRITE == exp_write))
    else $error("[BRIDGE_SVA] APB SETUP mismatch: PSEL=%b exp=%b PADDR=%03h exp=%03h PWRITE=%0b exp=%0b",
                PSEL, exp_sel, PADDR, exp_paddr, PWRITE, exp_write);

  a_br_mapped_starts_apb : assert property (acc_mapped |-> ##[1:MAX_WAIT] (|PSEL))
    else $error("[BRIDGE_SVA] Mapped AHB transfer does not start an APB transfer");

  // --------------------------------------------------------------------------
  // Unmapped address: no APB, ERROR on AHB
  // --------------------------------------------------------------------------
  a_br_unmapped_no_apb : assert property (acc_unmapped |=> ((!(|PSEL)) until_with (HRESP && HREADYOUT)))
    else $error("[BRIDGE_SVA] APB transfer started for an unmapped address");

  a_br_unmapped_error : assert property (acc_unmapped |-> ##[1:MAX_WAIT] (HRESP && HREADYOUT))
    else $error("[BRIDGE_SVA] No ERROR response for an unmapped address");

  // --------------------------------------------------------------------------
  // APB result -> AHB response
  // --------------------------------------------------------------------------
  a_br_apb_err_to_ahb : assert property ((apb_done && apb_err) |-> ##[1:6] (HRESP && HREADYOUT))
    else $error("[BRIDGE_SVA] PSLVERR is not converted to AHB ERROR");

  a_br_apb_ok_to_ahb : assert property ((apb_done && !apb_err) |-> ##[1:2] (HREADYOUT && !HRESP))
    else $error("[BRIDGE_SVA] APB OKAY is not converted to AHB OKAY");

  // --------------------------------------------------------------------------
  // Cover
  // --------------------------------------------------------------------------
  c_br_unmapped   : cover property (acc_unmapped);
  c_br_apb_error  : cover property (apb_done && apb_err);
  c_br_write      : cover property (acc_mapped && HWRITE);
  c_br_read       : cover property (acc_mapped && !HWRITE);
  for(genvar idx = 0; idx < NUM_SLAVES; idx++) begin : g_cov
    c_br_slave : cover property (PSEL[idx] && PENABLE && PREADY[idx]);
  end

endmodule: bridge_sva

bind bridge_top bridge_sva #(
  .ADDR_WIDTH  (ADDR_WIDTH),
  .DATA_WIDTH  (DATA_WIDTH),
  .NUM_SLAVES  (NUM_SLAVES),
  .SLAVE_ABITS (SLAVE_ABITS)
) u_bridge_sva (.*);

`endif
