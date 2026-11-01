interface apb_if import definitions_pkg::*; (input logic PCLK, input logic PRESETn);

  logic[SLAVE_ABITS-1:0]      PADDR;    
  logic[2:0]                  PPROT;
  logic                       PSEL;
  logic                       PENABLE;
  logic                       PWRITE;
  logic[DATA_WIDTH-1:0]       PWDATA;
  logic[(DATA_WIDTH/8)-1:0]   PSTRB;

  logic                       PREADY;
  logic                       PSLVERR;
  logic[DATA_WIDTH-1:0]       PRDATA;

  // Driver clocking block (APB slave side: samples the request, drives the response)
  clocking drv_cb @(posedge PCLK);
    default input #1step output #1;
    input  PRESETn, PADDR, PPROT, PSEL, PENABLE, PWRITE, PWDATA, PSTRB;
    output PREADY, PSLVERR, PRDATA;
  endclocking: drv_cb

  // Monitor clocking block
  clocking mon_cb @(posedge PCLK);
    default input #1step;
    input PRESETn, PADDR, PPROT, PSEL, PENABLE, PWRITE, PWDATA, PSTRB;
    input PREADY, PSLVERR, PRDATA;
  endclocking: mon_cb

  modport DRV (clocking drv_cb, input PCLK, input PRESETn);
  modport MON (clocking mon_cb, input PCLK, input PRESETn);

endinterface: apb_if
