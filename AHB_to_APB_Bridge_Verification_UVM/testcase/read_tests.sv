// Group 3: AHB read transactions (VPlan 3.1 - 3.4)

// 3.1 Slave select by address and the boundary between two regions
class addr_decode_test extends base_test;
  `uvm_component_utils(addr_decode_test)

  function new(string name="addr_decode_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    bit[SLAVE_ABITS-1:0] offs[4] = '{12'h000, 12'h004, 12'h7FC, 12'hFFC};

    // First, second, middle and last word of every slave
    for(int idx = 0; idx < NUM_SLAVES; idx++)
      foreach(offs[i])
        do_read(SLAVE_ABASE[idx] + offs[i]);

    // Last word of a slave, then the first word of the next slave
    for(int idx = 0; idx < NUM_SLAVES - 1; idx++) begin
      do_read(SLAVE_ABASE[idx]     + 32'hFFC);
      do_read(SLAVE_ABASE[idx + 1] + 32'h000);
    end
  endtask: run_scenario

endclass: addr_decode_test


// 3.2 Narrow reads (byte, halfword)
class narrow_read_test extends base_test;
  `uvm_component_utils(narrow_read_test)

  function new(string name="narrow_read_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    addr_t word;

    for(int idx = 0; idx < NUM_SLAVES; idx++) begin
      word = SLAVE_ABASE[idx] + 32'h040;
      for(int off = 0; off < 4; off++)
        do_read(word + off, HSIZE_BYTE);
      for(int off = 0; off < 4; off += 2)
        do_read(word + off, HSIZE_HALF);
    end
  endtask: run_scenario

endclass: narrow_read_test


// 3.3 Wait states from 0 to 4, different on every slave and changed between the rounds
class wait_state_test extends base_test;
  `uvm_component_utils(wait_state_test)

  function new(string name="wait_state_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    addr_t base;
    data_t burst_data[];

    for(int round = 0; round < 5; round++) begin
      // In every round the four slaves have four different numbers of wait states
      foreach(cfg.apb_cfg_h[idx])
        cfg.apb_cfg_h[idx].wait_states = (round + idx) % 5;

      for(int idx = 0; idx < NUM_SLAVES; idx++) begin
        base = SLAVE_ABASE[idx] + 32'h080;
        make_data(4, 32'hD000_0000 + (round << 8) + (idx << 4), burst_data);

        do_read(base);
        do_write(base, 32'hA5A5_0000 + round);
        do_read(base);
        do_write_burst(base + 32'h10, HSIZE_WORD, HBURST_INCR4, burst_data);
        do_read(base + 32'h10, HSIZE_WORD, HBURST_INCR4);
      end
    end
  endtask: run_scenario

endclass: wait_state_test


// 3.4 The largest number of wait states that the testbench allows
class wait_state_max_test extends base_test;
  `uvm_component_utils(wait_state_max_test)

  function new(string name="wait_state_max_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  // The largest value accepted by env_cfg.check_cfg()
  virtual function void configure_cfg();
    cfg.apb_cfg_h[1].wait_states = TIMEOUT_CYCLES - 10;
  endfunction: configure_cfg

  virtual task run_scenario();
    do_write(SLAVE_ABASE[1] + 32'h010, 32'h1357_9BDF);
    do_read(SLAVE_ABASE[1] + 32'h010);
    do_read(SLAVE_ABASE[0] + 32'h010);     // a slave without wait states
  endtask: run_scenario

endclass: wait_state_max_test
