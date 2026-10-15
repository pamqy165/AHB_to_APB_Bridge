//=============================================================================
// Project       : AHB-Lite to APB4 Bridge Verification
//=============================================================================
// Filename      : ahb_if.sv
// Author        : (your name)
// Date          : 15-Oct-2026
//=============================================================================
// Description   : AHB-Lite interface (master side of the bridge)
//                 Only ONE AHB slave on the bus -> HREADY = HREADYOUT
//=============================================================================
`include "ahb_define.sv"

interface ahb_if(input logic HCLK, input logic HRESETn);

  // Master -> DUT
  logic                       HSEL;
  logic[`AHB_ADDR_WIDTH-1:0]  HADDR;
  logic[1:0]                  HTRANS;
  logic                       HWRITE;
  logic[2:0]                  HSIZE;
  logic[2:0]                  HBURST;
  logic[3:0]                  HPROT;
  logic                       HMASTLOCK;
  logic[`AHB_DATA_WIDTH-1:0]  HWDATA;
  logic                       HREADY;

  // DUT -> Master
  logic                       HREADYOUT;
  logic                       HRESP;
  logic[`AHB_DATA_WIDTH-1:0]  HRDATA;

  // Only one slave on the bus, so HREADY is looped back from HREADYOUT
  assign HREADY = HREADYOUT;

  // Driver clocking block
  clocking drv_cb @(posedge HCLK);
    default input #1step output #1;
    output HSEL, HADDR, HTRANS, HWRITE, HSIZE, HBURST, HPROT, HMASTLOCK, HWDATA;
    input  HRESETn, HREADY, HRESP, HRDATA;
  endclocking: drv_cb

  // Monitor clocking block (all input)
  clocking mon_cb @(posedge HCLK);
    default input #1step;
    input HSEL, HADDR, HTRANS, HWRITE, HSIZE, HBURST, HPROT, HMASTLOCK, HWDATA;
    input HRESETn, HREADY, HRESP, HRDATA;
  endclocking: mon_cb

  modport DRV (clocking drv_cb, input HCLK, input HRESETn);
  modport MON (clocking mon_cb, input HCLK, input HRESETn);

endinterface: ahb_if
