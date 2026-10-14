`timescale 1ns / 1ps

module apb_slave_model #(
    parameter ADDR_WIDTH                = 12,
    parameter DATA_WIDTH                = 32,
    parameter integer WAIT_CYCLES       = 0,
    parameter [ADDR_WIDTH-1:0] ERR_ADDR = {{(ADDR_WIDTH-2){1'b1}}, 2'b00},      // 0xFFC
    parameter ALWAYS_READY              = 0
)(
    input  wire                        PCLK,
    input  wire                        PRESETn,
    input  wire [ADDR_WIDTH-1:0]       PADDR,
    input  wire [2:0]                  PPROT,  
    input  wire                        PSEL,
    input  wire                        PENABLE,
    input  wire                        PWRITE,
    input  wire [DATA_WIDTH-1:0]       PWDATA,
    input  wire [(DATA_WIDTH/8)-1:0]   PSTRB,

    output wire                        PREADY,
    output wire [DATA_WIDTH-1:0]       PRDATA,
    output wire                        PSLVERR
);

    localparam DEPTH = 1 << (ADDR_WIDTH-2);

    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];
    reg [7:0]            wait_cnt;

    integer i;
    initial for (i = 0; i < DEPTH; i = i + 1)
        mem[i] = 32'hA500_0000 | i;

    wire [ADDR_WIDTH-3:0] widx         = PADDR[ADDR_WIDTH-1:2];
    wire                  access_phase = PSEL && PENABLE;
    wire                  ready_int    = ALWAYS_READY || (wait_cnt >= WAIT_CYCLES);
    wire                  done         = access_phase && ready_int;
    wire                  addr_err     = (widx == ERR_ADDR[ADDR_WIDTH-1:2]);

    assign PREADY  = ALWAYS_READY ? 1'b1 : done;
    assign PSLVERR = done && addr_err;
    assign PRDATA  = (done && !PWRITE) ? mem[widx] : {DATA_WIDTH{1'bx}};

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) wait_cnt <= 8'd0;
        else if (access_phase) begin
            if (!ready_int)
                wait_cnt <= wait_cnt + 8'd1;
            else begin
                wait_cnt <= 8'd0;
                if (PWRITE && !addr_err) begin
                    if (PSTRB[0]) mem[widx][7:0]   <= PWDATA[7:0];
                    if (PSTRB[1]) mem[widx][15:8]  <= PWDATA[15:8];
                    if (PSTRB[2]) mem[widx][23:16] <= PWDATA[23:16];
                    if (PSTRB[3]) mem[widx][31:24] <= PWDATA[31:24];
                end
            end
        end
        else
            wait_cnt <= 8'd0;
    end

endmodule