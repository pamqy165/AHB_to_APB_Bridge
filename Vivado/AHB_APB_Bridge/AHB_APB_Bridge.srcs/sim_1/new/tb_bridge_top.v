`timescale 1ns / 1ps

module tb_bridge_top;

    // ===========================================================================
    // CLOCK & RESET
    // ===========================================================================
    reg HCLK;
    reg HRESETn;

    initial HCLK = 1'b0;
    always #5 HCLK = ~HCLK;     // 100MHz

    // ===========================================================================
    // AHB-LITE MASTER SIDE
    // ===========================================================================
    reg             HSEL;
    reg  [31:0]     HADDR;
    reg  [1:0]      HTRANS;
    reg             HWRITE;
    reg  [2:0]      HSIZE;
    reg  [2:0]      HBURST;
    reg  [3:0]      HPROT;
    reg             HMASTLOCK;
    reg  [31:0]     HWDATA;

    wire            HREADYOUT;
    wire            HREADY = HREADYOUT;     // only one slave on the bus
    wire            HRESP;
    wire [31:0]     HRDATA;

    // ===========================================================================
    // APB4 SIDE
    // ===========================================================================
    wire [11:0]     PADDR;
    wire [2:0]      PPROT;
    wire [3:0]      PSEL;
    wire            PENABLE;
    wire            PWRITE;
    wire [31:0]     PWDATA;
    wire [3:0]      PSTRB;

    wire [3:0]      PREADY;
    wire [3:0]      PSLVERR;
    wire [127:0]    PRDATA;

    // ===========================================================================
    // DUT
    // ===========================================================================
    bridge_top #(
        .ADDR_WIDTH  (32),
        .DATA_WIDTH  (32),
        .NUM_SLAVES  (4),
        .SLAVE_ABITS (12)
    ) dut (
        .HCLK      (HCLK),
        .HRESETn   (HRESETn),
        .HSEL      (HSEL),
        .HADDR     (HADDR),
        .HTRANS    (HTRANS),
        .HWRITE    (HWRITE),
        .HSIZE     (HSIZE),
        .HBURST    (HBURST),
        .HPROT     (HPROT),
        .HMASTLOCK (HMASTLOCK),
        .HREADY    (HREADY),
        .HWDATA    (HWDATA),
        .HREADYOUT (HREADYOUT),
        .HRESP     (HRESP),
        .HRDATA    (HRDATA),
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

    // ===========================================================================
    // 4 APB SLAVE MODELS
    // ===========================================================================
    // slave0, slave3 : no wait state, PSLVERR at offset 0xFFC
    // slave1         : 3 wait states, PSLVERR at offset 0xFFC
    // slave2         : 1 wait state,  PSLVERR at offset 0x010
    apb_slave_model #(.WAIT_CYCLES(0), .ERR_ADDR(12'hFFC), .ALWAYS_READY(1)) u_slave0 (
        .PCLK    (HCLK),
        .PRESETn (HRESETn),
        .PADDR   (PADDR),
        .PPROT   (PPROT),
        .PSEL    (PSEL[0]),
        .PENABLE (PENABLE),
        .PWRITE  (PWRITE),
        .PWDATA  (PWDATA),
        .PSTRB   (PSTRB),
        .PREADY  (PREADY[0]),
        .PRDATA  (PRDATA[31:0]),
        .PSLVERR (PSLVERR[0])
    );

    apb_slave_model #(.WAIT_CYCLES(3), .ERR_ADDR(12'hFFC)) u_slave1 (
        .PCLK    (HCLK),
        .PRESETn (HRESETn),
        .PADDR   (PADDR),
        .PPROT   (PPROT),
        .PSEL    (PSEL[1]),
        .PENABLE (PENABLE),
        .PWRITE  (PWRITE),
        .PWDATA  (PWDATA),
        .PSTRB   (PSTRB),
        .PREADY  (PREADY[1]),
        .PRDATA  (PRDATA[63:32]),
        .PSLVERR (PSLVERR[1])
    );

    apb_slave_model #(.WAIT_CYCLES(1), .ERR_ADDR(12'h010)) u_slave2 (
        .PCLK    (HCLK),
        .PRESETn (HRESETn),
        .PADDR   (PADDR),
        .PPROT   (PPROT),
        .PSEL    (PSEL[2]),
        .PENABLE (PENABLE),
        .PWRITE  (PWRITE),
        .PWDATA  (PWDATA),
        .PSTRB   (PSTRB),
        .PREADY  (PREADY[2]),
        .PRDATA  (PRDATA[95:64]),
        .PSLVERR (PSLVERR[2])
    );

    apb_slave_model #(.WAIT_CYCLES(0), .ERR_ADDR(12'hFFC), .ALWAYS_READY(1)) u_slave3 (
        .PCLK    (HCLK),
        .PRESETn (HRESETn),
        .PADDR   (PADDR),
        .PPROT   (PPROT),
        .PSEL    (PSEL[3]),
        .PENABLE (PENABLE),
        .PWRITE  (PWRITE),
        .PWDATA  (PWDATA),
        .PSTRB   (PSTRB),
        .PREADY  (PREADY[3]),
        .PRDATA  (PRDATA[127:96]),
        .PSLVERR (PSLVERR[3])
    );

    // ===========================================================================
    // WATCHDOG
    // ===========================================================================
    initial begin
        #2_000_000;
        $display("### TIMEOUT: DUT hang ###");
        $finish;
    end

    // ===========================================================================
    // CHECK TASKS
    // ===========================================================================
    integer pass_count = 0;
    integer fail_count = 0;

    localparam [31:0] MASK_WORD = 32'hFFFF_FFFF;
    localparam [31:0] MASK_BIT  = 32'h0000_0001;

    // Compare only the bits selected by mask
    task automatic check(input [511:0] name, input [31:0] exp, input [31:0] got, input [31:0] mask);
        begin
            if ((exp & mask) === (got & mask)) begin
                pass_count = pass_count + 1;
                $display("[PASS] %0s : exp = %08h got = %08h", name, exp & mask, got & mask);
            end
            else begin
                fail_count = fail_count + 1;
                $display("[FAIL] %0t %0s : exp = %08h got = %08h", $time, name, exp & mask, got & mask);
            end
        end
    endtask

    task automatic fail(input [511:0] msg);
        begin
            fail_count = fail_count + 1;
            $display("[FAIL] %0t %0s", $time, msg);
        end
    endtask

    // ===========================================================================
    // HELPER FUNCTIONS
    // ===========================================================================

    // Put write data on the right byte lane
    function [31:0] lane_shift(input [31:0] addr, input [2:0] size, input [31:0] data);
        begin
            case (size)
                3'b001:  lane_shift = addr[1] ? {data[15:0], 16'h0} : {16'h0, data[15:0]};
                3'b000:  lane_shift = {24'h0, data[7:0]} << {addr[1:0], 3'b000};
                default: lane_shift = data;
            endcase
        end
    endfunction

    // Which byte lanes are valid for this address/size
    function [31:0] lane_mask(input [31:0] addr, input [2:0] size);
        begin
            case (size)
                3'b001:  lane_mask = addr[1] ? 32'hFFFF_0000 : 32'h0000_FFFF;
                3'b000:  lane_mask = 32'h0000_00FF << {addr[1:0], 3'b000};
                default: lane_mask = 32'hFFFF_FFFF;
            endcase
        end
    endfunction

    // ===========================================================================
    // REFERENCE MODEL
    // =========================================================================
    reg [31:0] ref_mem [0:4095];
    integer    mem_idx;

    initial for (mem_idx = 0; mem_idx < 4096; mem_idx = mem_idx + 1)
        ref_mem[mem_idx] = 32'hA500_0000 | (mem_idx & 1023);

    function is_err_addr(input [31:0] addr);
        begin
            if (addr[31:14] != 18'h20000) is_err_addr = 1'b1;
            else if (addr[13:12] == 2'd2) is_err_addr = (addr[11:2] == 10'd4);
            else                          is_err_addr = (addr[11:2] == 10'h3FF);
        end
    endfunction

    // ===========================================================================
    // TRANSACTION TABLE
    // ===========================================================================
    reg [31:0] p_addr  [0:7];
    reg        p_wr    [0:7];
    reg [2:0]  p_size  [0:7];
    reg [31:0] p_wdata [0:7];
    reg [31:0] p_rdata [0:7];   // captured by the driver
    reg        p_resp  [0:7];   // captured by the driver

    // Describe beat trans_idx
    task automatic set_p(input integer trans_idx, input [31:0] addr, input wr, input [2:0] size, input [31:0] wd);
        begin
            p_addr[trans_idx]  = addr;
            p_wr[trans_idx]    = wr;
            p_size[trans_idx]  = size;
            p_wdata[trans_idx] = wd;
        end
    endtask

    // ===========================================================================
    // DRIVER : back-to-back (AHB pipeline)
    // ===========================================================================
    task automatic ahb_run(input integer num_trans);
        integer addr_idx, data_idx, done_trans;
        reg     ready_trans;
        begin
            addr_idx    = 0; 
            data_idx    = -1; 
            done_trans  = 0;

            @(posedge HCLK); #1;
            HTRANS <= 2'b10;    // NONSEQ
            HADDR  <= p_addr[0];
            HWRITE <= p_wr[0];  
            HSIZE  <= p_size[0];

            while (done_trans < num_trans) begin
                @(posedge HCLK);
                ready_trans = HREADY;     // sample BEFORE the DUT updates
                if (ready_trans) begin
                    if (data_idx >= 0) begin  // data phase of beat data_idx finished
                        p_rdata[data_idx]   = HRDATA;
                        p_resp[data_idx]    = HRESP;
                        done_trans          = done_trans + 1;
                    end
                    if (addr_idx < num_trans) begin 
                        data_idx = addr_idx; 
                        addr_idx = addr_idx + 1; 
                    end
                    else data_idx = -1;
                end
                
                #1;
                if (ready_trans) begin
                    if (addr_idx < num_trans) begin // next address phase
                        HTRANS <= 2'b10;
                        HADDR  <= p_addr[addr_idx];
                        HWRITE <= p_wr[addr_idx];
                        HSIZE  <= p_size[addr_idx];
                    end
                    else HTRANS <= 2'b00;   // IDLE
                    if (data_idx >= 0 && p_wr[data_idx])
                        HWDATA <= lane_shift(p_addr[data_idx], p_size[data_idx], p_wdata[data_idx]);
                end
            end

            @(posedge HCLK); #1;
        end
    endtask

    // ===========================================================================
    // SCOREBOARD : compare what the driver captured with the reference model
    // ===========================================================================
    task automatic score_beats(input integer num_trans);
        integer    trans_idx;
        reg        exp_err;
        reg [11:0] mem_idx;
        reg [31:0] byte_mask;
        begin
            for (trans_idx = 0; trans_idx < num_trans; trans_idx = trans_idx + 1) begin
                exp_err = is_err_addr(p_addr[trans_idx]);
                mem_idx     = p_addr[trans_idx][13:2];
                byte_mask    = lane_mask(p_addr[trans_idx], p_size[trans_idx]);

                check(p_wr[trans_idx] ? "write HRESP" : "read HRESP", exp_err, p_resp[trans_idx], MASK_BIT);

                if (!exp_err) begin
                    if (p_wr[trans_idx])
                        ref_mem[mem_idx] = (ref_mem[mem_idx] & ~byte_mask) | 
                                           (lane_shift(p_addr[trans_idx], p_size[trans_idx], p_wdata[trans_idx]) & byte_mask);
                    else
                        check("read data", ref_mem[mem_idx], p_rdata[trans_idx], byte_mask);
                end
            end
        end
    endtask

    // ===========================================================================
    // SINGLE TRANSFER TASKS (used by simple tests)
    // ===========================================================================
    task automatic ahb_write(input [31:0] addr, input [2:0] size, input [31:0] data);
        begin
            set_p(0, addr, 1'b1, size, data);
            ahb_run(1);
            score_beats(1);
        end
    endtask

    task automatic ahb_read(input [31:0] addr, input [2:0] size);
        begin
            set_p(0, addr, 1'b0, size, 32'h0);
            ahb_run(1);
            score_beats(1);
        end
    endtask

    // ===========================================================================
    // TEST SEQUENCE
    // ===========================================================================
    initial begin
        $dumpfile("tb_bridge_top.vcd");
        $dumpvars(0, tb_bridge_top);

        HSEL      = 1'b1;
        HTRANS    = 2'b00;
        HADDR     = 32'h0;
        HWRITE    = 1'b0;
        HSIZE     = 3'b010;
        HBURST    = 3'b000;
        HPROT     = 4'b0011;
        HMASTLOCK = 1'b0;
        HWDATA    = 32'h0;

        HRESETn = 1'b0;
        repeat (5) @(posedge HCLK);
        #1;
        HRESETn = 1'b1;
        repeat (2) @(posedge HCLK);
        #1;

        $display("========== TEST 1: values after reset ==========");
        check("HREADYOUT", 1'b1, HREADYOUT, MASK_BIT);
        check("HRESP",     1'b0, HRESP,     MASK_BIT);
        check("PENABLE",   1'b0, PENABLE,   MASK_BIT);
        check("PSEL",      1'b0, |PSEL,     MASK_BIT);
 
        $display("========== TEST 2: word write/read on 4 slaves ==========");
        ahb_write(32'h8000_0004, 3'b010, 32'hAAAA_0000);
        ahb_write(32'h8000_1004, 3'b010, 32'h1111_2222);
        ahb_write(32'h8000_2004, 3'b010, 32'h3333_4444);
        ahb_write(32'h8000_3004, 3'b010, 32'h5555_6666);
        ahb_read (32'h8000_0004, 3'b010);
        ahb_read (32'h8000_1004, 3'b010);
        ahb_read (32'h8000_2004, 3'b010); 
        ahb_read (32'h8000_3004, 3'b010);

        $display("========== TEST 3: byte / halfword write (PSTRB) ==========");
        ahb_write(32'h8000_0008, 3'b010, 32'hDEAD_BEEF);    // word
        ahb_write(32'h8000_0009, 3'b000, 32'h0000_00AB);    // byte, lane 1
        ahb_write(32'h8000_000A, 3'b001, 32'h0000_CDEF);    // halfword, upper
        ahb_read (32'h8000_0008, 3'b010);                   // whole word
        ahb_read (32'h8000_0009, 3'b000);                   // byte read
        ahb_read (32'h8000_000A, 3'b001);                   // halfword read

        $display("========== TEST 4: slaves with wait states (slave1: 3, slave2: 1) ==========");
        ahb_write(32'h8000_1008, 3'b010, 32'hCAFE_F00D);
        ahb_read (32'h8000_1008, 3'b010);
        ahb_write(32'h8000_2008, 3'b010, 32'h0BAD_F00D);
        ahb_read (32'h8000_2008, 3'b010);

        $display("========== TEST 5: unmapped address -> ERROR ==========");
        ahb_read (32'h9000_0000, 3'b010);
        ahb_write(32'h9000_0000, 3'b010, 32'hBAD0_BAD0);

        $display("========== TEST 6: slave returns PSLVERR -> ERROR ==========");
        ahb_read (32'h8000_2010, 3'b010);       // slave2, offset 0x010
        ahb_write(32'h8000_2010, 3'b010, 32'hBAD0_BAD0);
        ahb_read (32'h8000_1FFC, 3'b010);       // slave1, offset 0xFFC
        ahb_write(32'h8000_1FFC, 3'b010, 32'hBAD0_BAD0);

        $display("========== TEST 7: back-to-back transfers (no idle between) ==========");
        // W W R R across two slaves
        set_p(0, 32'h8000_0034, 1'b1, 3'b010, 32'hA0A0_0001);
        set_p(1, 32'h8000_1034, 1'b1, 3'b010, 32'hB0B0_0002);
        set_p(2, 32'h8000_0034, 1'b0, 3'b010, 32'h0);
        set_p(3, 32'h8000_1034, 1'b0, 3'b010, 32'h0);
        ahb_run(4);
        score_beats(4);

        // W R R W on the same and different slaves
        set_p(0, 32'h8000_3038, 1'b1, 3'b010, 32'hC0C0_0003);
        set_p(1, 32'h8000_3038, 1'b0, 3'b010, 32'h0);
        set_p(2, 32'h8000_2038, 1'b0, 3'b010, 32'h0);
        set_p(3, 32'h8000_2038, 1'b1, 3'b010, 32'hD0D0_0004);
        ahb_run(4);
        score_beats(4);

        $display("========== TEST 8: valid transfers right after an ERROR ==========");
        // error read, then valid write, valid read of the same address
        set_p(0, 32'h9000_0000, 1'b0, 3'b010, 32'h0);
        set_p(1, 32'h8000_0040, 1'b1, 3'b010, 32'hE0E0_0005);
        set_p(2, 32'h8000_0040, 1'b0, 3'b010, 32'h0);
        ahb_run(3);
        score_beats(3);

        // valid write, error write (must NOT change memory), valid read back
        set_p(0, 32'h8000_0044, 1'b1, 3'b010, 32'hF0F0_0006);
        set_p(1, 32'h8000_2010, 1'b1, 3'b010, 32'hBAD0_BAD0);
        set_p(2, 32'h8000_0044, 1'b0, 3'b010, 32'h0);
        ahb_run(3);
        score_beats(3);

        repeat (5) @(posedge HCLK);

        // ===========================================================================
        // SUMMARY
        // ===========================================================================
        $display("\n=====================================================");
        $display("  SIMULATION SUMMARY");
        $display("  PASS : %0d", pass_count);
        $display("  FAIL : %0d", fail_count);
        $display("  TOTAL: %0d", pass_count + fail_count);
        if (fail_count == 0)
            $display("  RESULT: ALL TESTS PASSED");
        else
            $display("  RESULT: %0d TEST(S) FAILED - check waveform", fail_count);
        $display("=====================================================");
        $finish;
    end

endmodule