// Group 4: Burst and back-to-back transfers (VPlan 4.1 - 4.8)
// A burst is checked beat by beat by the scoreboard. After a write burst, the same burst is read back.

// 4.1 INCR4, INCR8, INCR16: write and read, from the start of the slave and up to the 1KB boundary
class incr_burst_test extends base_test;
  `uvm_component_utils(incr_burst_test)

  function new(string name="incr_burst_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    hburst_e bursts[3] = '{HBURST_INCR4, HBURST_INCR8, HBURST_INCR16};
    int      num_beats;
    addr_t   addr;
    data_t   wdata[];

    for(int idx = 0; idx < NUM_SLAVES; idx++)
      foreach(bursts[b]) begin
        num_beats = get_burst_length(bursts[b]);
        for(int pos = 0; pos < 2; pos++) begin
          // pos 0: the start of the slave. pos 1: the burst ends exactly at the 1KB boundary
          addr = SLAVE_ABASE[idx] + ((pos == 0) ? 32'h000 : (32'h400 - num_beats * 4));
          make_data(num_beats, 32'hD000_0000 + (idx << 16) + (b << 12) + (pos << 8), wdata);
          do_write_burst(addr, HSIZE_WORD, bursts[b], wdata);
          do_read(addr, HSIZE_WORD, bursts[b]);
        end
      end
  endtask: run_scenario

endclass: incr_burst_test


// 4.2 WRAP4, WRAP8, WRAP16: the start address is in the middle of the wrap window
class wrap_burst_test extends base_test;
  `uvm_component_utils(wrap_burst_test)

  function new(string name="wrap_burst_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    hburst_e bursts[3] = '{HBURST_WRAP4, HBURST_WRAP8, HBURST_WRAP16};
    int      num_beats;
    addr_t   addr;
    data_t   wdata[];

    for(int idx = 0; idx < NUM_SLAVES; idx++)
      foreach(bursts[b]) begin
        num_beats = get_burst_length(bursts[b]);
        // 0x100 is aligned to every wrap window (16, 32 and 64 bytes): the start is half a window later
        addr = SLAVE_ABASE[idx] + 32'h100 + num_beats * 4 / 2;
        make_data(num_beats, 32'hE000_0000 + (idx << 16) + (b << 12), wdata);
        do_write_burst(addr, HSIZE_WORD, bursts[b], wdata);
        do_read(addr, HSIZE_WORD, bursts[b]);
      end
  endtask: run_scenario

endclass: wrap_burst_test


// 4.3 INCR burst with an undefined length: 1, 2, 7 and 16 beats
class incr_undef_burst_test extends base_test;
  `uvm_component_utils(incr_undef_burst_test)

  function new(string name="incr_undef_burst_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    int unsigned lengths[4] = '{1, 2, 7, 16};
    addr_t       addr;
    data_t       wdata[];

    for(int idx = 0; idx < NUM_SLAVES; idx++)
      foreach(lengths[n]) begin
        addr = SLAVE_ABASE[idx] + 32'h100;
        make_data(lengths[n], 32'hF000_0000 + (idx << 16) + (n << 12), wdata);
        do_write_burst(addr, HSIZE_WORD, HBURST_INCR, wdata, -1, lengths[n]);
        do_read(addr, HSIZE_WORD, HBURST_INCR, -1, lengths[n]);
      end
  endtask: run_scenario

endclass: incr_undef_burst_test


// 4.4 Burst of narrow transfers (byte, halfword), then read back the words that it touched
class burst_narrow_test extends base_test;
  `uvm_component_utils(burst_narrow_test)

  function new(string name="burst_narrow_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  // Read every word which holds at least one of the "bytes" bytes starting at first_addr
  local task read_back(addr_t first_addr, int unsigned bytes);
    addr_t cur  = first_addr & ~32'h3;
    addr_t last = (first_addr + bytes - 1) & ~32'h3;
    while(cur <= last) begin
      do_read(cur);
      cur += 4;
    end
  endtask: read_back

  virtual task run_scenario();
    hsize_e  sizes[2]  = '{HSIZE_BYTE, HSIZE_HALF};
    hburst_e bursts[3] = '{HBURST_INCR4, HBURST_WRAP4, HBURST_INCR8};
    int      num_beats;
    int      bytes;
    addr_t   region;
    addr_t   start;

    for(int idx = 0; idx < NUM_SLAVES; idx++)
      foreach(sizes[s])
        foreach(bursts[b]) begin
          num_beats = get_burst_length(bursts[b]);
          bytes     = num_beats << int'(sizes[s]);
          region    = SLAVE_ABASE[idx] + 32'h200;     // aligned to the biggest wrap window (16 bytes)
          if(is_wrap(bursts[b])) begin
            start = region + bytes / 2;                // middle of the wrap window
            do_write_random(start, sizes[s], bursts[b]);
            read_back(region, bytes);
          end
          else begin
            start = region + (1 << int'(sizes[s]));    // not word aligned for a byte burst
            do_write_random(start, sizes[s], bursts[b]);
            read_back(start, bytes);
          end
        end
  endtask: run_scenario

endclass: burst_narrow_test


// 4.5 Invalid cycles (IDLE, BUSY, HSEL = 0) are ignored, valid transfers after them work
class invalid_transfer_test extends base_test;
  `uvm_component_utils(invalid_transfer_test)

  function new(string name="invalid_transfer_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    addr_t mapped   = SLAVE_ABASE[1] + 32'h020;
    addr_t unmapped = 32'h9000_0000;

    do_invalid(mapped, ahb_transaction::CYCLE_IDLE, 2);
    do_read(mapped);

    do_invalid(mapped, ahb_transaction::CYCLE_BUSY, 2);
    do_write(mapped, 32'h0BAD_CAFE);

    do_invalid(mapped, ahb_transaction::CYCLE_HSEL_LOW, 2);
    do_read(mapped);

    // HSEL = 0 with an address of no slave: ignored too, no ERROR response
    do_invalid(unmapped, ahb_transaction::CYCLE_HSEL_LOW, 2);
    do_read(mapped);
  endtask: run_scenario

endclass: invalid_transfer_test


// 4.6 Back-to-back transfers of the same type
class b2b_same_type_test extends base_test;
  `uvm_component_utils(b2b_same_type_test)

  function new(string name="b2b_same_type_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  // Address of the i-th transfer: slaves in turn, a different offset each time
  local function addr_t pick_addr(int i);
    return SLAVE_ABASE[i % NUM_SLAVES] + 32'h040 + 32'h010 * i;
  endfunction: pick_addr

  virtual task run_scenario();
    ahb_b2b_sequence rd_seq = ahb_b2b_sequence::type_id::create("rd_seq");
    ahb_b2b_sequence wr_seq = ahb_b2b_sequence::type_id::create("wr_seq");
    ahb_b2b_sequence rb_seq = ahb_b2b_sequence::type_id::create("rb_seq");

    // 8 reads, then 8 writes, then 8 reads of the data just written, each group without IDLE inside
    for(int i = 0; i < 8; i++) begin
      rd_seq.add_read(pick_addr(i));
      wr_seq.add_write_single(pick_addr(i), 32'hAB00_0000 + i);
      rb_seq.add_read(pick_addr(i));
    end
    rd_seq.start(env_h.ahb_agt.sequencer);
    wr_seq.start(env_h.ahb_agt.sequencer);
    rb_seq.start(env_h.ahb_agt.sequencer);
  endtask: run_scenario

endclass: b2b_same_type_test


// 4.7 Back-to-back transfers of different types, on every slave
class b2b_mixed_test extends base_test;
  `uvm_component_utils(b2b_mixed_test)

  function new(string name="b2b_mixed_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    addr_t base;

    for(int idx = 0; idx < NUM_SLAVES; idx++) begin
      ahb_b2b_sequence wr_rd = ahb_b2b_sequence::type_id::create("wr_rd");
      ahb_b2b_sequence rd_wr = ahb_b2b_sequence::type_id::create("rd_wr");
      ahb_b2b_sequence wwr   = ahb_b2b_sequence::type_id::create("wwr");

      base = SLAVE_ABASE[idx];

      // Write, then read the same address
      wr_rd.add_write_single(base + 32'h100, 32'h1111_0000 + idx);
      wr_rd.add_read(base + 32'h100);
      wr_rd.start(env_h.ahb_agt.sequencer);

      // Read, then write
      rd_wr.add_read(base + 32'h104);
      rd_wr.add_write_single(base + 32'h104, 32'h2222_0000 + idx);
      rd_wr.add_read(base + 32'h104);
      rd_wr.start(env_h.ahb_agt.sequencer);

      // Write, write, then read the first address
      wwr.add_write_single(base + 32'h108, 32'h3333_0000 + idx);
      wwr.add_write_single(base + 32'h10C, 32'h4444_0000 + idx);
      wwr.add_read(base + 32'h108);
      wwr.add_read(base + 32'h10C);
      wwr.start(env_h.ahb_agt.sequencer);
    end
  endtask: run_scenario

endclass: b2b_mixed_test


// 4.8 Back-to-back transfers over the four slaves, which have different wait states
class b2b_cross_slave_test extends base_test;
  `uvm_component_utils(b2b_cross_slave_test)

  function new(string name="b2b_cross_slave_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual function void configure_cfg();
    cfg.apb_cfg_h[0].wait_states = 2;
    cfg.apb_cfg_h[1].wait_states = 0;
    cfg.apb_cfg_h[2].wait_states = 3;
    cfg.apb_cfg_h[3].wait_states = 1;
  endfunction: configure_cfg

  virtual task run_scenario();
    ahb_b2b_sequence mix_seq = ahb_b2b_sequence::type_id::create("mix_seq");
    ahb_b2b_sequence wr_seq  = ahb_b2b_sequence::type_id::create("wr_seq");
    ahb_b2b_sequence rd_seq  = ahb_b2b_sequence::type_id::create("rd_seq");

    // Slave 0, 1, 2, 3, 0, 1, ... with a write and a read in turn
    for(int i = 0; i < 12; i++) begin
      if(i % 2 == 0) mix_seq.add_write_single(SLAVE_ABASE[i % NUM_SLAVES] + 32'h020 + 4 * i, 32'h5500_0000 + i);
      else           mix_seq.add_read(SLAVE_ABASE[i % NUM_SLAVES] + 32'h020 + 4 * i);
    end
    mix_seq.start(env_h.ahb_agt.sequencer);

    // Write the four slaves, then read the four slaves, then the first slave again
    for(int idx = 0; idx < NUM_SLAVES; idx++) begin
      wr_seq.add_write_single(SLAVE_ABASE[idx] + 32'h200, 32'h6600_0000 + idx);
      rd_seq.add_read(SLAVE_ABASE[idx] + 32'h200);
    end
    rd_seq.add_read(SLAVE_ABASE[0] + 32'h200);
    wr_seq.start(env_h.ahb_agt.sequencer);
    rd_seq.start(env_h.ahb_agt.sequencer);
  endtask: run_scenario

endclass: b2b_cross_slave_test
