`timescale 1ns / 1ps
module apb_controller #(
    parameter DATA_WIDTH  = 32,
    parameter NUM_SLAVES  = 4,
    parameter SLAVE_ABITS = 12
)(
    input  wire                       HCLK,
    input  wire                       HRESETn,
    input  wire [DATA_WIDTH-1:0]      HWDATA,

    // Decoded transaction information from ahb_slv_interface
    input  wire                       next_read,
    input  wire                       next_write,
    input  wire                       next_unmapped,
    input  wire [NUM_SLAVES-1:0]      next_sel,
    input  wire [SLAVE_ABITS-1:0]     next_addr,
    input  wire [2:0]                 next_pprot,
    input  wire [(DATA_WIDTH/8)-1:0]  next_pstrb,

    // AHB-Lite response interface
    output reg                        HREADYOUT,
    output reg                        HRESP,
    output reg  [DATA_WIDTH-1:0]      HRDATA,

    // APB4 master interface
    output reg  [SLAVE_ABITS-1:0]     PADDR,
    output reg  [2:0]                 PPROT,
    output reg  [NUM_SLAVES-1:0]      PSEL,
    output reg                        PENABLE,
    output reg                        PWRITE,
    output reg  [DATA_WIDTH-1:0]      PWDATA,
    output reg  [(DATA_WIDTH/8)-1:0]  PSTRB,

    input  wire [NUM_SLAVES-1:0]              PREADY,
    input  wire [NUM_SLAVES-1:0]              PSLVERR,
    input  wire [NUM_SLAVES*DATA_WIDTH-1:0]   PRDATA
);

    localparam [2:0]
        S_IDLE     = 3'd0,
        S_WWAIT    = 3'd1,
        S_SETUP_RD = 3'd2,
        S_SETUP_WR = 3'd3,
        S_ACCESS   = 3'd4,
        S_ERR1     = 3'd5,
        S_ERR2     = 3'd6;

    reg [2:0]                state;

    reg [NUM_SLAVES-1:0]     sel_q;
    reg [SLAVE_ABITS-1:0]    haddr_q;
    reg [2:0]                pprot_q;
    reg [(DATA_WIDTH/8)-1:0] pstrb_q;
    reg [DATA_WIDTH-1:0]     hwdata_q;

    // ===========================================================================
    // APB RESPONSE MULTIPLEXING
    // ===========================================================================
    // Select PREADY, PSLVERR, and PRDATA from the currently active APB slave.
    // The selection is based on the registered slave-select signal sel_q.
    // ===========================================================================
    wire ready_sel = |(PREADY  & sel_q);
    wire err_sel   = |(PSLVERR & sel_q);
    wire [DATA_WIDTH-1:0] rdata_sel =
        ({DATA_WIDTH{sel_q[0]}} & PRDATA[1*DATA_WIDTH-1 -: DATA_WIDTH]) |
        ({DATA_WIDTH{sel_q[1]}} & PRDATA[2*DATA_WIDTH-1 -: DATA_WIDTH]) |
        ({DATA_WIDTH{sel_q[2]}} & PRDATA[3*DATA_WIDTH-1 -: DATA_WIDTH]) |
        ({DATA_WIDTH{sel_q[3]}} & PRDATA[4*DATA_WIDTH-1 -: DATA_WIDTH]);

    always @(posedge HCLK or negedge HRESETn) begin
        if (!HRESETn) begin
            state     <= S_IDLE;
            HREADYOUT <= 1'b1;                
            HRESP     <= 1'b0;
            HRDATA    <= {DATA_WIDTH{1'b0}};

            PADDR     <= {SLAVE_ABITS{1'b0}};
            PPROT     <= 3'd0;
            PSEL      <= {NUM_SLAVES{1'b0}};
            PENABLE   <= 1'b0;
            PWRITE    <= 1'b0;
            PWDATA    <= {DATA_WIDTH{1'b0}};
            PSTRB     <= {(DATA_WIDTH/8){1'b0}};

            sel_q     <= {NUM_SLAVES{1'b0}};
            haddr_q   <= {SLAVE_ABITS{1'b0}};
            pprot_q   <= 3'd0;
            pstrb_q   <= {(DATA_WIDTH/8){1'b0}};
            hwdata_q  <= {DATA_WIDTH{1'b0}};
        end
        else begin
            HRESP <= 1'b0;  
            case (state)
                S_IDLE: begin
                    PSEL      <= {NUM_SLAVES{1'b0}};
                    PENABLE   <= 1'b0;
                    HREADYOUT <= 1'b1;
                    if (next_read) begin
                        sel_q     <= next_sel;
                        haddr_q   <= next_addr;
                        pprot_q   <= next_pprot;
                        HREADYOUT <= 1'b0;
                        state     <= S_SETUP_RD;
                    end
                    else if (next_write) begin
                        sel_q     <= next_sel;
                        haddr_q   <= next_addr;
                        pprot_q   <= next_pprot;
                        pstrb_q   <= next_pstrb;   
                        HREADYOUT <= 1'b0;
                        state     <= S_WWAIT;
                    end
                    else if (next_unmapped) begin
                        HREADYOUT <= 1'b0;
                        state     <= S_ERR1;
                    end
                    else state <= S_IDLE;
                end

                S_WWAIT: begin
                    hwdata_q  <= HWDATA;  
                    HREADYOUT <= 1'b0;
                    state     <= S_SETUP_WR;
                end

                S_SETUP_RD: begin
                    PSEL      <= sel_q;
                    PENABLE   <= 1'b0;
                    PWRITE    <= 1'b0;
                    PADDR     <= haddr_q;
                    PPROT     <= pprot_q;
                    PSTRB     <= {(DATA_WIDTH/8){1'b0}};
                    HREADYOUT <= 1'b0;
                    state     <= S_ACCESS;
                end

                S_SETUP_WR: begin
                    PSEL      <= sel_q;
                    PENABLE   <= 1'b0;
                    PWRITE    <= 1'b1;
                    PADDR     <= haddr_q;
                    PPROT     <= pprot_q;
                    PWDATA    <= hwdata_q;
                    PSTRB     <= pstrb_q;
                    HREADYOUT <= 1'b0;
                    state     <= S_ACCESS;
                end

                S_ACCESS: begin
                    PENABLE <= 1'b1;
                    if (!(PENABLE & ready_sel)) begin
                        HREADYOUT <= 1'b0;
                        state     <= S_ACCESS;
                    end
                    else if (err_sel) begin
                        HREADYOUT <= 1'b0;
                        PSEL      <= {NUM_SLAVES{1'b0}}; 
                        PENABLE   <= 1'b0;
                        state     <= S_ERR1;
                    end
                    else begin
                        if (!PWRITE) HRDATA <= rdata_sel;
                        HREADYOUT <= 1'b1;
                        PSEL      <= {NUM_SLAVES{1'b0}};
                        PENABLE   <= 1'b0;

                        if (next_read) begin
                            sel_q   <= next_sel;
                            haddr_q <= next_addr;
                            pprot_q <= next_pprot;
                            state   <= S_SETUP_RD;
                        end
                        else if (next_write) begin
                            sel_q   <= next_sel;
                            haddr_q <= next_addr;
                            pprot_q <= next_pprot;
                            pstrb_q <= next_pstrb;
                            state   <= S_WWAIT;
                        end
                        else if (next_unmapped) state <= S_ERR1;
                        else state <= S_IDLE;
                    end
                end

                S_ERR1: begin
                    PSEL      <= {NUM_SLAVES{1'b0}};
                    PENABLE   <= 1'b0;
                    HRESP     <= 1'b1;
                    HREADYOUT <= 1'b0;
                    state     <= S_ERR2;
                end

                S_ERR2: begin
                    HRESP     <= 1'b1;
                    HREADYOUT <= 1'b1;

                    if (next_read) begin
                        sel_q   <= next_sel;
                        haddr_q <= next_addr;
                        pprot_q <= next_pprot;
                        state   <= S_SETUP_RD;
                    end
                    else if (next_write) begin
                        sel_q   <= next_sel;
                        haddr_q <= next_addr;
                        pprot_q <= next_pprot;
                        pstrb_q <= next_pstrb;
                        state   <= S_WWAIT;
                    end
                    else if (next_unmapped) state <= S_ERR1;
                    else state <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule