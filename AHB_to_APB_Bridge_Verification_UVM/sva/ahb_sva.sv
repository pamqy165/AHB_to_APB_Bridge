//=============================================================================
// Project       : AHB-Lite to APB4 Bridge Verification
//=============================================================================
// Filename      : ahb_sva.sv
// Author        : (your name)
// Date          : 15-Oct-2026
//=============================================================================
// Description   : AHB-Lite protocol checker, bound into ahb_if
//                 - a_ahb_m_*  : check the master (stimulus of ahb_agent)
//                 - a_ahb_s_*  : check the slave response of the DUT
//=============================================================================
`ifndef GUARD_AHB_SVA__SV
`define GUARD_AHB_SVA__SV

module ahb_sva
  import definitions_pkg::*;
#(
  parameter int MAX_WAIT = 32       // max HREADYOUT low cycles
)(
  input logic                   HCLK,
  input logic                   HRESETn,
  input logic                   HSEL,
  input logic [ADDR_WIDTH-1:0]  HADDR,
  input logic [1:0]             HTRANS,
  input logic                   HWRITE,
  input logic [2:0]             HSIZE,
  input logic [2:0]             HBURST,
  input logic [3:0]             HPROT,
  input logic [DATA_WIDTH-1:0]  HWDATA,
  input logic                   HREADY,
  input logic                   HREADYOUT,
  input logic                   HRESP,
  input logic [DATA_WIDTH-1:0]  HRDATA
);

  default clocking cb @(posedge HCLK); endclocking
  default disable iff (!HRESETn);

  // --------------------------------------------------------------------------
  // Bus tracking
  // --------------------------------------------------------------------------
  logic                  valid_xfer;     // NONSEQ / SEQ in address phase
  logic                  dp_vld;         // data phase belongs to a real transfer
  logic                  dp_wr;
  logic                  prev_valid;     // last accepted address phase was a real transfer
  logic                  last_write;
  logic [2:0]            last_size;
  logic [2:0]            last_burst;
  logic [3:0]            last_prot;
  logic [ADDR_WIDTH-1:0] last_addr;
  logic [ADDR_WIDTH-1:0] burst_start;
  int unsigned           beat_cnt;       // accepted beats of the current burst

  assign valid_xfer = HSEL && HTRANS[1];

  always_ff @(posedge HCLK or negedge HRESETn) begin
    if(!HRESETn) begin
      dp_vld      <= 1'b0;
      dp_wr       <= 1'b0;
      prev_valid  <= 1'b0;
      last_write  <= 1'b0;
      last_size   <= '0;
      last_burst  <= '0;
      last_prot   <= '0;
      last_addr   <= '0;
      burst_start <= '0;
      beat_cnt    <= 0;
    end
    else if(HREADY === 1'b1) begin
      dp_vld     <= valid_xfer;
      dp_wr      <= HWRITE;
      prev_valid <= valid_xfer;
      if(valid_xfer) begin
        last_write <= HWRITE;
        last_size  <= HSIZE;
        last_burst <= HBURST;
        last_prot  <= HPROT;
        last_addr  <= HADDR;
        if(HTRANS == 2'b10) begin
          burst_start <= HADDR;
          beat_cnt    <= 1;
        end
        else beat_cnt <= beat_cnt + 1;
      end
    end
  end

  // --------------------------------------------------------------------------
  // Master checks (stimulus)
  // --------------------------------------------------------------------------
  a_ahb_m_trans_known : assert property (!$isunknown(HTRANS))
    else $error("[AHB_SVA] HTRANS is X/Z");

  a_ahb_m_ctrl_known : assert property (valid_xfer |-> !$isunknown({HADDR,HWRITE,HSIZE,HBURST,HPROT}))
    else $error("[AHB_SVA] Address/control is X/Z in a valid transfer");

  a_ahb_m_size_legal : assert property (valid_xfer |-> (HSIZE <= 3'b010))
    else $error("[AHB_SVA] HSIZE %0d is not supported by the bridge", HSIZE);

  a_ahb_m_align : assert property (valid_xfer |->
      ((HSIZE == 3'b000) ||
       (HSIZE == 3'b001 && HADDR[0]   == 1'b0) ||
       (HSIZE == 3'b010 && HADDR[1:0] == 2'b00)))
    else $error("[AHB_SVA] Unaligned address %08h for HSIZE %0d", HADDR, HSIZE);

  /** Address phase is held while HREADY is low (ERROR first cycle: master may cancel) */
  a_ahb_m_addr_stable : assert property ((valid_xfer && !HREADY && !HRESP) |=>
      $stable({HSEL,HTRANS,HADDR,HWRITE,HSIZE,HBURST,HPROT}))
    else $error("[AHB_SVA] Address/control changed while HREADY is low");

  a_ahb_m_wdata_stable : assert property ((dp_vld && dp_wr && !HREADY) |=> $stable(HWDATA))
    else $error("[AHB_SVA] HWDATA changed while HREADY is low");

  a_ahb_m_seq_after_xfer : assert property ((HSEL && HTRANS == 2'b11) |-> prev_valid)
    else $error("[AHB_SVA] SEQ transfer without a previous transfer");

  a_ahb_m_seq_ctrl : assert property ((HSEL && HTRANS == 2'b11) |->
      (HWRITE == last_write && HSIZE == last_size && HBURST == last_burst && HPROT == last_prot))
    else $error("[AHB_SVA] Control signals changed inside a burst");

  a_ahb_m_seq_addr : assert property ((HSEL && HTRANS == 2'b11) |->
      (HADDR == calc_beat_addr(burst_start, HSIZE, HBURST, beat_cnt)))
    else $error("[AHB_SVA] Wrong SEQ address %08h (burst start %08h, beat %0d)", HADDR, burst_start, beat_cnt);

  a_ahb_m_seq_len : assert property ((HSEL && HTRANS == 2'b11 && HBURST != 3'b001) |->
      (beat_cnt < get_burst_length(HBURST)))
    else $error("[AHB_SVA] Too many beats for HBURST %0d (beat %0d)", HBURST, beat_cnt);

  a_ahb_m_1kb : assert property ((HSEL && HTRANS == 2'b11) |-> (HADDR[ADDR_WIDTH-1:10] == last_addr[ADDR_WIDTH-1:10]))
    else $error("[AHB_SVA] Burst crosses a 1KB boundary");

  // --------------------------------------------------------------------------
  // Slave response checks (DUT)
  // --------------------------------------------------------------------------
  a_ahb_s_reset : assert property (@(posedge HCLK) disable iff (1'b0)
      !HRESETn |-> (HREADYOUT === 1'b1 && HRESP === 1'b0))
    else $error("[AHB_SVA] HREADYOUT/HRESP wrong during reset");

  a_ahb_s_resp_known : assert property (!$isunknown({HREADYOUT,HRESP}))
    else $error("[AHB_SVA] HREADYOUT/HRESP is X/Z");

  /** IDLE (no transfer): zero wait state OKAY */
  a_ahb_s_idle_okay : assert property (!dp_vld |-> (HREADYOUT && !HRESP))
    else $error("[AHB_SVA] No transfer but HREADYOUT=%0b HRESP=%0b", HREADYOUT, HRESP);

  /** ERROR is a two-cycle response: HREADY low then HREADY high */
  a_ahb_s_err_first : assert property ($rose(HRESP) |-> !HREADYOUT)
    else $error("[AHB_SVA] ERROR response must start with HREADYOUT low");

  a_ahb_s_err_two_cycle : assert property ((HRESP && !HREADYOUT) |=> (HRESP && HREADYOUT))
    else $error("[AHB_SVA] ERROR response is not 2 cycles");

  a_ahb_s_err_needs_xfer : assert property (HRESP |-> dp_vld)
    else $error("[AHB_SVA] ERROR response without a transfer");

  a_ahb_s_wait_bound : assert property (!HREADYOUT |-> ##[1:MAX_WAIT] HREADYOUT)
    else $error("[AHB_SVA] HREADYOUT is low for more than %0d cycles", MAX_WAIT);

  a_ahb_s_rdata_known : assert property ((dp_vld && !dp_wr && HREADYOUT && !HRESP) |-> !$isunknown(HRDATA))
    else $error("[AHB_SVA] HRDATA is X/Z at the end of an OKAY read");

  // --------------------------------------------------------------------------
  // Cover
  // --------------------------------------------------------------------------
  c_ahb_wait      : cover property (dp_vld && !HREADYOUT && !HRESP);
  c_ahb_error     : cover property (HRESP && HREADYOUT);
  c_ahb_seq       : cover property (HSEL && HTRANS == 2'b11 && HREADY);
  c_ahb_wrap_seq  : cover property (HSEL && HTRANS == 2'b11 && HREADY && HBURST inside {3'b010,3'b100,3'b110});
  c_ahb_b2b       : cover property ((valid_xfer && HREADY) ##[1:3] (valid_xfer && HREADY));

endmodule: ahb_sva

bind ahb_if ahb_sva u_ahb_sva (.*);

`endif
