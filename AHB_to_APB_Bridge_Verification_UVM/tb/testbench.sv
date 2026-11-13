`timescale 1ns / 1ps
`include "uvm_macros.svh"

module testbench;
  import uvm_pkg::*;
  import definitions_pkg::*;
  import ahb_pkg::*;
  import apb_pkg::*;
  import env_pkg::*;
  import test_pkg::*;

  // --------------------------------------------------------------------------
  // Clock & reset
  // --------------------------------------------------------------------------
  logic HCLK;
  logic HRESETn;
  
  initial HCLK = 1'b0;
  always #5 HCLK =~ HCLK;    //100MHz

  reset_if rst_if(.HCLK(HCLK));
  assign HRESETn = rst_if.HRESETn;

  // --------------------------------------------------------------------------
  // Interfaces
  // --------------------------------------------------------------------------
  ahb_if ahb_vif(.HCLK(HCLK), .HRESETn(HRESETn));
  apb_if apb_vif[NUM_SLAVES](.PCLK(HCLK), .PRESETn(HRESETn));

  // Only one AHB slave on the bus: HREADY (output of the interconnect mux) = HREADYOUT of the bridge
  assign ahb_vif.HREADY = ahb_vif.HREADYOUT;

  // --------------------------------------------------------------------------
  // APB side of the DUT
  // --------------------------------------------------------------------------
  logic[SLAVE_ABITS-1:0]            PADDR;
  logic[2:0]                        PPROT;
  logic[NUM_SLAVES-1:0]             PSEL;
  logic                             PENABLE;
  logic                             PWRITE;
  logic[DATA_WIDTH-1:0]             PWDATA;
  logic[STRB_WIDTH-1:0]             PSTRB;
  logic[NUM_SLAVES-1:0]             PREADY;
  logic[NUM_SLAVES-1:0]             PSLVERR;
  logic[NUM_SLAVES*DATA_WIDTH-1:0]  PRDATA;

  bridge_top #(
    .ADDR_WIDTH  (ADDR_WIDTH),
    .DATA_WIDTH  (DATA_WIDTH),
    .NUM_SLAVES  (NUM_SLAVES),
    .SLAVE_ABITS (SLAVE_ABITS)
  ) dut (
    .HCLK      (HCLK),
    .HRESETn   (HRESETn),
    .HSEL      (ahb_vif.HSEL),
    .HADDR     (ahb_vif.HADDR),
    .HTRANS    (ahb_vif.HTRANS),
    .HWRITE    (ahb_vif.HWRITE),
    .HSIZE     (ahb_vif.HSIZE),
    .HBURST    (ahb_vif.HBURST),
    .HPROT     (ahb_vif.HPROT),
    .HMASTLOCK (ahb_vif.HMASTLOCK),
    .HREADY    (ahb_vif.HREADY),
    .HWDATA    (ahb_vif.HWDATA),
    .HREADYOUT (ahb_vif.HREADYOUT),
    .HRESP     (ahb_vif.HRESP),
    .HRDATA    (ahb_vif.HRDATA),
    .PADDR     (PADDR),
    .PPROT     (PPROT),
    .PSEL      (PSEL),
    .PENABLE   (PENABLE),
    .PWRITE    (PWRITE),
    .PWDATA    (PWDATA),
    .PSTRB     (PSTRB),
    .PREADY    (PREADY),
    .PSLVERR   (PSLVERR),
    .PRDATA    (PRDATA)
  );

  // Connect the shared APB signals and the slave N signals to interface N
  generate
    for(genvar idx = 0; idx < NUM_SLAVES; idx++) begin : g_apb
      assign apb_vif[idx].PADDR    = PADDR;
      assign apb_vif[idx].PPROT    = PPROT;
      assign apb_vif[idx].PSEL     = PSEL[idx];
      assign apb_vif[idx].PENABLE  = PENABLE;
      assign apb_vif[idx].PWRITE   = PWRITE;
      assign apb_vif[idx].PWDATA   = PWDATA;
      assign apb_vif[idx].PSTRB    = PSTRB;
      assign PREADY[idx]           = apb_vif[idx].PREADY;
      assign PSLVERR[idx]          = apb_vif[idx].PSLVERR;
      assign PRDATA[idx*DATA_WIDTH +: DATA_WIDTH] = apb_vif[idx].PRDATA;
    end
  endgenerate

  // --------------------------------------------------------------------------
  // UVM configuration and test start
  // --------------------------------------------------------------------------
  initial begin
    uvm_config_db#(virtual reset_if)::set(null, "uvm_test_top", "rst_vif", rst_if);
    uvm_config_db#(virtual ahb_if)::set(null, "uvm_test_top", "ahb_vif", ahb_vif);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "apb_vif_0", apb_vif[0]);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "apb_vif_1", apb_vif[1]);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "apb_vif_2", apb_vif[2]);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "apb_vif_3", apb_vif[3]);
    run_test();
  end

endmodule: testbench
