// Group 5: Errors, PSLVERR and unmapped addresses (VPlan 5.1 - 5.6)
// A slave answers PSLVERR at the word whose offset is set with set_slave_error().
// The scoreboard expects HRESP = ERROR for that word and for every unmapped address.

// 5.1 PSLVERR on read and write, on every slave
class slverr_test extends base_test;
  `uvm_component_utils(slverr_test)

  function new(string name="slverr_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    bit[SLAVE_ABITS-1:0] err_off = 12'h040;
    addr_t               bad_addr;
    addr_t               good_addr;

    for(int idx = 0; idx < NUM_SLAVES; idx++) begin
      bad_addr  = SLAVE_ABASE[idx] + err_off;
      good_addr = SLAVE_ABASE[idx] + 32'h044;

      // Only this slave answers PSLVERR in this round
      set_slave_error(idx, 1, err_off);

      do_read(bad_addr);
      do_write(bad_addr, 32'hBAD0_0000 + idx);

      // A word of the same slave without error
      do_write(good_addr, 32'h600D_0000 + idx);
      do_read(good_addr);

      // The same offset in the next slave is not affected
      do_read(SLAVE_ABASE[(idx + 1) % NUM_SLAVES] + err_off);

      set_slave_error(idx, 0);
    end
  endtask: run_scenario

endclass: slverr_test


// 5.2 A write which gets PSLVERR does not change the slave memory
class slverr_write_no_update_test extends base_test;
  `uvm_component_utils(slverr_write_no_update_test)

  function new(string name="slverr_write_no_update_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    bit[SLAVE_ABITS-1:0] off = 12'h050;
    addr_t               addr;

    for(int idx = 0; idx < NUM_SLAVES; idx++) begin
      addr = SLAVE_ABASE[idx] + off;

      do_write(addr, 32'h1111_AAAA);              // background value, no error yet
      set_slave_error(idx, 1, off);
      do_write(addr, 32'h2222_BBBB);              // this write gets PSLVERR
      set_slave_error(idx, 0);
      do_read(addr);                              // must still be the background value
    end
  endtask: run_scenario

endclass: slverr_write_no_update_test


// 5.3 Normal transfers right after an error (no IDLE between), PSLVERR first and unmapped second
class error_recovery_test extends base_test;
  `uvm_component_utils(error_recovery_test)

  function new(string name="error_recovery_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    ahb_b2b_sequence slverr_seq   = ahb_b2b_sequence::type_id::create("slverr_seq");
    ahb_b2b_sequence unmapped_seq = ahb_b2b_sequence::type_id::create("unmapped_seq");

    set_slave_error(0, 1, 12'h080);

    // PSLVERR on a read, then normal transfers to the same slave and to another slave
    slverr_seq.add_read(SLAVE_ABASE[0] + 32'h080);                 // error
    slverr_seq.add_read(SLAVE_ABASE[0] + 32'h084);
    slverr_seq.add_write_single(SLAVE_ABASE[0] + 32'h088, 32'h7777_0001);
    slverr_seq.add_read(SLAVE_ABASE[0] + 32'h088);
    slverr_seq.add_read(SLAVE_ABASE[1] + 32'h080);
    slverr_seq.add_write_single(SLAVE_ABASE[0] + 32'h080, 32'h7777_0002);   // error
    slverr_seq.add_read(SLAVE_ABASE[2] + 32'h084);
    slverr_seq.start(env_h.ahb_agt.sequencer);

    // Unmapped address, then normal transfers
    unmapped_seq.add_read(32'h9000_0000);                          // error
    unmapped_seq.add_read(SLAVE_ABASE[0] + 32'h084);
    unmapped_seq.add_write_single(32'h9000_0010, 32'h7777_0003);   // error
    unmapped_seq.add_write_single(SLAVE_ABASE[2] + 32'h090, 32'h7777_0004);
    unmapped_seq.add_read(SLAVE_ABASE[2] + 32'h090);
    unmapped_seq.start(env_h.ahb_agt.sequencer);

    set_slave_error(0, 0);
  endtask: run_scenario

endclass: error_recovery_test


// 5.4 PSLVERR on one beat of a burst: the first, a middle and the last beat
class error_in_burst_test extends base_test;
  `uvm_component_utils(error_in_burst_test)

  function new(string name="error_in_burst_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    hburst_e bursts[2] = '{HBURST_INCR4, HBURST_WRAP4};
    addr_t   start;
    addr_t   beat_addr;
    data_t   wdata[];

    foreach(bursts[b])
      for(int k = 0; k < 4; k++) begin
        // The error moves from slave to slave with the beat
        start     = SLAVE_ABASE[k] + ((bursts[b] == HBURST_WRAP4) ? 32'h108 : 32'h100);
        beat_addr = calc_beat_addr(start, HSIZE_WORD, bursts[b], k);
        make_data(4, 32'h8000_0000 + (b << 8) + (k << 4), wdata);

        set_slave_error(k, 1, beat_addr[SLAVE_ABITS-1:0]);
        do_read(start, HSIZE_WORD, bursts[b]);
        do_write_burst(start, HSIZE_WORD, bursts[b], wdata);
        set_slave_error(k, 0);
      end
  endtask: run_scenario

endclass: error_in_burst_test


// 5.5 Unmapped addresses: single read and write
class unmapped_single_test extends base_test;
  `uvm_component_utils(unmapped_single_test)

  function new(string name="unmapped_single_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    addr_t bad_addr[5] = '{32'h0000_0000, 32'h7FFF_FFFC, 32'h8000_4000, 32'h9000_0000, 32'hFFFF_FFFC};

    foreach(bad_addr[i]) begin
      do_read(bad_addr[i]);
      do_write(bad_addr[i], 32'hDEAD_0000 + i);
    end

    // The slaves still hold their initial data
    for(int idx = 0; idx < NUM_SLAVES; idx++)
      do_read(SLAVE_ABASE[idx] + 32'h008);
  endtask: run_scenario

endclass: unmapped_single_test


// 5.6 Unmapped bursts, and mapped / unmapped transfers one after another
class unmapped_burst_test extends base_test;
  `uvm_component_utils(unmapped_burst_test)

  function new(string name="unmapped_burst_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    ahb_b2b_sequence mix_seq = ahb_b2b_sequence::type_id::create("mix_seq");
    data_t           wdata[];

    make_data(4, 32'h9A9A_0000, wdata);

    // Bursts to an unmapped region: every beat gets ERROR
    do_read(32'h9000_0000, HSIZE_WORD, HBURST_INCR4);
    do_write_burst(32'h9000_0000, HSIZE_WORD, HBURST_INCR4, wdata);
    do_read(32'h9000_0008, HSIZE_WORD, HBURST_WRAP4);
    do_write_burst(32'h9000_0008, HSIZE_WORD, HBURST_WRAP4, wdata);

    // Mapped, unmapped, mapped, ... without IDLE in between
    mix_seq.add_write_single(SLAVE_ABASE[0] + 32'h020, 32'h0A0A_0001);
    mix_seq.add_read(32'h9000_0000);
    mix_seq.add_write_single(SLAVE_ABASE[1] + 32'h020, 32'h0A0A_0002);
    mix_seq.add_write(32'h9000_0200, HSIZE_WORD, HBURST_INCR4, wdata);
    mix_seq.add_read(SLAVE_ABASE[1] + 32'h020);
    mix_seq.add_read(32'hFFFF_FFFC);
    mix_seq.add_read(SLAVE_ABASE[0] + 32'h020);
    mix_seq.start(env_h.ahb_agt.sequencer);
  endtask: run_scenario

endclass: unmapped_burst_test
