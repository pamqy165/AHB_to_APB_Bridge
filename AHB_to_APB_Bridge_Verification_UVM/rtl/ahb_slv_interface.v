`timescale 1ns / 1ps
module ahb_slv_interface #(
    parameter ADDR_WIDTH  = 32,
    parameter DATA_WIDTH  = 32,
    parameter NUM_SLAVES  = 4,
    parameter SLAVE_ABITS = 12
)(
    input  wire [ADDR_WIDTH-1:0]     HADDR,
    input  wire [1:0]                HTRANS,
    input  wire                      HWRITE,
    input  wire [2:0]                HSIZE,
    input  wire [3:0]                HPROT,
    input  wire                      HSEL,
    input  wire                      HREADY, 

    output wire                      next_read,
    output wire                      next_write,
    output wire                      next_unmapped,
    output wire [NUM_SLAVES-1:0]     next_sel,
    output wire [SLAVE_ABITS-1:0]    next_addr,
    output wire [2:0]                next_pprot,
    output wire [(DATA_WIDTH/8)-1:0] next_pstrb
);

    // ===========================================================================
    // APB SLAVE BASE ADDRESSES
    // ===========================================================================
    localparam [ADDR_WIDTH-1:0]
        S0_BASE = 32'h8000_0000,
        S1_BASE = 32'h8000_1000,
        S2_BASE = 32'h8000_2000,
        S3_BASE = 32'h8000_3000;

    wire match_s0 = (HADDR[ADDR_WIDTH-1:SLAVE_ABITS] == S0_BASE[ADDR_WIDTH-1:SLAVE_ABITS]);
    wire match_s1 = (HADDR[ADDR_WIDTH-1:SLAVE_ABITS] == S1_BASE[ADDR_WIDTH-1:SLAVE_ABITS]);
    wire match_s2 = (HADDR[ADDR_WIDTH-1:SLAVE_ABITS] == S2_BASE[ADDR_WIDTH-1:SLAVE_ABITS]);
    wire match_s3 = (HADDR[ADDR_WIDTH-1:SLAVE_ABITS] == S3_BASE[ADDR_WIDTH-1:SLAVE_ABITS]);

    assign next_sel = {match_s3, match_s2, match_s1, match_s0};

    // ===========================================================================
    // AHB TRANSACTION QUALIFICATION
    // ===========================================================================
    wire next_trans_valid = (HTRANS == 2'b10) || (HTRANS == 2'b11);   // NONSEQ | SEQ
    wire next_in_range    = |next_sel;
    wire next_qualified   = HSEL && HREADY && next_trans_valid;

    assign next_unmapped  = next_qualified && !next_in_range;
    assign next_read      = next_qualified &&  next_in_range && !HWRITE;
    assign next_write     = next_qualified &&  next_in_range &&  HWRITE;
    assign next_addr      = HADDR[SLAVE_ABITS-1:0];

    // ===========================================================================
    // AHB HPROT TO APB PPROT MAPPING
    // ===========================================================================
    // Convert AHB protection attributes to the corresponding APB PPROT format.
    // PPROT[2]: Instruction  (1) / Data (0)
    // PPROT[1]: Non-secure   (1) / Secure (0)
    // PPROT[0]: Privileged   (1) / Normal (0)
    //
    // HPROT[0]: Opcode fetch (0) / Data access (1)
    // HPROT[1]: User access  (0) / Privileged access (1)
    // ===========================================================================
    assign next_pprot = {~HPROT[0], 1'b1, HPROT[1]};

    // ===========================================================================
    // BYTE STROBE GENERATION
    // ===========================================================================
    // Generate APB byte strobes from the AHB transfer size and address.
    // The calculation is performed combinationally during the address phase.
    // The APB controller latches the resulting value when the transaction is accepted.
    // ===========================================================================
    function [3:0] calc_pstrb;
        input [1:0] size;
        input [1:0] addr_lsb;
        begin
            case (size)
                2'b10:   calc_pstrb = 4'b1111;                          // word
                2'b01:   calc_pstrb = addr_lsb[1] ? 4'b1100 : 4'b0011;  // halfword
                2'b00: begin                                            // byte
                    case (addr_lsb)
                        2'b00: calc_pstrb = 4'b0001;
                        2'b01: calc_pstrb = 4'b0010;
                        2'b10: calc_pstrb = 4'b0100;
                        2'b11: calc_pstrb = 4'b1000;
                        default: calc_pstrb = 4'b0000;
                    endcase
                end
                default: calc_pstrb = 4'b0000;
            endcase
        end
    endfunction

    assign next_pstrb = calc_pstrb(HSIZE[1:0], HADDR[1:0]);

endmodule