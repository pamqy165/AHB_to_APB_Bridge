//=============================================================================
// Project       : AHB-Lite to APB4 Bridge Verification
//=============================================================================
// Filename      : apb_if.sv
// Author        : (your name)
// Date          : 15-Oct-2026
//=============================================================================
// Description   : APB4 interface of ONE slave. Instantiate one per slave.
//                 Shared signals (PADDR, PENABLE...) and PSEL[i] of the bridge
//                 are connected in testbench top.
//=============================================================================
`include "apb_define.sv"

interface apb_if(input logic PCLK, input logic PRESETn);

  // Bridge -> Slave
  logic[`APB_ADDR_WIDTH-1:0]      PADDR;
  logic[2:0]                      PPROT;
  logic                           PSEL;
  logic                           PENABLE;
  logic                           PWRITE;
  logic[`APB_DATA_WIDTH-1:0]      PWDATA;
  logic[(`APB_DATA_WIDTH/8)-1:0]  PSTRB;

  // Slave -> Bridge
  logic                           PREADY;
  logic                           PSLVERR;
  logic[`APB_DATA_WIDTH-1:0]      PRDATA;

  // Driver (slave responder) clocking block
  clocking drv_cb @(posedge PCLK);
    default input #1step output #1;
    input  PRESETn, PADDR, PPROT, PSEL, PENABLE, PWRITE, PWDATA, PSTRB;
    output PREADY, PSLVERR, PRDATA;
  endclocking: drv_cb

  // Monitor clocking block (all input)
  clocking mon_cb @(posedge PCLK);
    default input #1step;
    input PRESETn, PADDR, PPROT, PSEL, PENABLE, PWRITE, PWDATA, PSTRB;
    input PREADY, PSLVERR, PRDATA;
  endclocking: mon_cb

  modport DRV (clocking drv_cb, input PCLK, input PRESETn);
  modport MON (clocking mon_cb, input PCLK, input PRESETn);

endinterface: apb_if
