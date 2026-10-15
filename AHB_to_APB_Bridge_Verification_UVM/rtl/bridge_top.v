`timescale 1ns / 1ps
module bridge_top #(
    parameter ADDR_WIDTH  = 32,
    parameter DATA_WIDTH  = 32,
    parameter NUM_SLAVES  = 4,
    parameter SLAVE_ABITS = 12
)(
    input  wire                       HCLK,
    input  wire                       HRESETn,
    input  wire                       HSEL,
    input  wire [ADDR_WIDTH-1:0]      HADDR,
    input  wire [1:0]                 HTRANS,
    input  wire                       HWRITE,
    input  wire [2:0]                 HSIZE,
    input  wire [2:0]                 HBURST,
    input  wire [3:0]                 HPROT,
    input  wire                       HMASTLOCK,
    input  wire                       HREADY,
    input  wire [DATA_WIDTH-1:0]      HWDATA,

    output wire                       HREADYOUT,
    output wire                       HRESP,
    output wire [DATA_WIDTH-1:0]      HRDATA,

    output wire [SLAVE_ABITS-1:0]     PADDR,
    output wire [2:0]                 PPROT,
    output wire [NUM_SLAVES-1:0]      PSEL,
    output wire                       PENABLE,
    output wire                       PWRITE,
    output wire [DATA_WIDTH-1:0]      PWDATA,
    output wire [(DATA_WIDTH/8)-1:0]  PSTRB,

    input  wire [NUM_SLAVES-1:0]              PREADY,
    input  wire [NUM_SLAVES-1:0]              PSLVERR,
    input  wire [NUM_SLAVES*DATA_WIDTH-1:0]   PRDATA
);

    // HBURST and HMASTLOCK are reserved for interface completeness.
    // They are currently not used by the bridge transaction logic.

    wire                       w_next_read, w_next_write, w_next_unmapped;
    wire [NUM_SLAVES-1:0]      w_next_sel;
    wire [SLAVE_ABITS-1:0]     w_next_addr;
    wire [2:0]                 w_next_pprot;
    wire [(DATA_WIDTH/8)-1:0]  w_next_pstrb;

    ahb_slv_interface #(
        .ADDR_WIDTH  (ADDR_WIDTH),
        .DATA_WIDTH  (DATA_WIDTH),
        .NUM_SLAVES  (NUM_SLAVES),
        .SLAVE_ABITS (SLAVE_ABITS)
    ) u_ahb_slv_interface (
        .HADDR         (HADDR),
        .HTRANS        (HTRANS),
        .HWRITE        (HWRITE),
        .HSIZE         (HSIZE),
        .HPROT         (HPROT),
        .HSEL          (HSEL),
        .HREADY        (HREADY),
        .next_read     (w_next_read),
        .next_write    (w_next_write),
        .next_unmapped (w_next_unmapped),
        .next_sel      (w_next_sel),
        .next_addr     (w_next_addr),
        .next_pprot    (w_next_pprot),
        .next_pstrb    (w_next_pstrb)
    );

    apb_controller #(
        .DATA_WIDTH  (DATA_WIDTH),
        .NUM_SLAVES  (NUM_SLAVES),
        .SLAVE_ABITS (SLAVE_ABITS)
    ) u_apb_controller (
        .HCLK          (HCLK),
        .HRESETn       (HRESETn),
        .HWDATA        (HWDATA),
        .next_read     (w_next_read),
        .next_write    (w_next_write),
        .next_unmapped (w_next_unmapped),
        .next_sel      (w_next_sel),
        .next_addr     (w_next_addr),
        .next_pprot    (w_next_pprot),
        .next_pstrb    (w_next_pstrb),
        .HREADYOUT     (HREADYOUT),
        .HRESP         (HRESP),
        .HRDATA        (HRDATA),
        .PADDR         (PADDR),
        .PPROT         (PPROT),
        .PSEL          (PSEL),
        .PENABLE       (PENABLE),
        .PWRITE        (PWRITE),
        .PWDATA        (PWDATA),
        .PSTRB         (PSTRB),
        .PREADY        (PREADY),
        .PSLVERR       (PSLVERR),
        .PRDATA        (PRDATA)
    );

endmodule