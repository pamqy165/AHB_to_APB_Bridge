interface ahb_if import definitions_pkg::*; (input logic HCLK, input logic HRESETn);

  logic                   HSEL;
  logic[ADDR_WIDTH-1:0]   HADDR;
  logic[1:0]              HTRANS;
  logic                   HWRITE;
  logic[2:0]              HSIZE;
  logic[2:0]              HBURST;
  logic[3:0]              HPROT;
  logic                   HMASTLOCK;
  logic[DATA_WIDTH-1:0]   HWDATA;
  logic                   HREADY;

  logic                   HREADYOUT;
  logic                   HRESP;
  logic[DATA_WIDTH-1:0]   HRDATA;

  // Driver clocking block
  clocking drv_cb @(posedge HCLK);
    default input #1step output #1;
    output HSEL, HADDR, HTRANS, HWRITE, HSIZE, HBURST, HPROT, HMASTLOCK, HWDATA;
    input  HRESETn, HREADY, HRESP, HRDATA;
  endclocking: drv_cb

  // Monitor clocking block
  clocking mon_cb @(posedge HCLK);
    default input #1step;
    input HSEL, HADDR, HTRANS, HWRITE, HSIZE, HBURST, HPROT, HMASTLOCK, HWDATA;
    input HRESETn, HREADY, HRESP, HRDATA;
  endclocking: mon_cb

  modport DRV (clocking drv_cb, input HCLK, input HRESETn);
  modport MON (clocking mon_cb, input HCLK, input HRESETn);

endinterface: ahb_if
