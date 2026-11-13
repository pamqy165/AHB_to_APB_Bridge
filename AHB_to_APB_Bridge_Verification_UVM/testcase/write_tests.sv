// Group 2: AHB write transactions (VPlan 2.1 - 2.4)
// The tests only create the traffic. Data is checked by the scoreboard (every read is compared with
// the reference memory), so a write is verified by the read that follows it.

// 2.1 Write a word with special patterns, then read it back
class write_readback_test extends base_test;
  `uvm_component_utils(write_readback_test)

  function new(string name="write_readback_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    data_t pattern[$] = '{32'h0000_0000, 32'hFFFF_FFFF, 32'hA5A5_A5A5, 32'h5A5A_5A5A};
    addr_t addr;

    // Walking-1: a single 1 moves through every bit
    for(int bit_idx = 0; bit_idx < DATA_WIDTH; bit_idx++)
      pattern.push_back(data_t'(1) << bit_idx);

    for(int idx = 0; idx < NUM_SLAVES; idx++) begin
      addr = SLAVE_ABASE[idx] + 32'h020;
      foreach(pattern[i]) begin
        do_write(addr, pattern[i]);
        do_read(addr);
      end
    end
  endtask: run_scenario

endclass: write_readback_test


// 2.2 Write several slaves and addresses, then read back (no write lands in the wrong place)
class no_aliasing_test extends base_test;
  `uvm_component_utils(no_aliasing_test)

  function new(string name="no_aliasing_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    bit[SLAVE_ABITS-1:0] offs[3] = '{12'h004, 12'h040, 12'h400};

    // 1. The same offset in the four slaves, four different values, no read in between
    for(int idx = 0; idx < NUM_SLAVES; idx++)
      do_write(SLAVE_ABASE[idx] + 32'h010, 32'hC0DE_0010 + (idx << 16));

    // 2. Three different offsets in one slave
    foreach(offs[i])
      do_write(SLAVE_ABASE[1] + offs[i], 32'hB0B0_0000 + offs[i]);

    // 3. Read everything back
    for(int idx = 0; idx < NUM_SLAVES; idx++)
      do_read(SLAVE_ABASE[idx] + 32'h010);
    foreach(offs[i])
      do_read(SLAVE_ABASE[1] + offs[i]);
  endtask: run_scenario

endclass: no_aliasing_test


// 2.3 Narrow writes (byte, halfword): only the byte lanes of the transfer change
class narrow_write_test extends base_test;
  `uvm_component_utils(narrow_write_test)

  function new(string name="narrow_write_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    addr_t word;

    for(int idx = 0; idx < NUM_SLAVES; idx++) begin
      word = SLAVE_ABASE[idx] + 32'h030;

      // Background word
      do_write(word, 32'h1122_3344);
      do_read(word);

      // One byte at every offset, the data is placed on the byte lane of the address
      for(int off = 0; off < 4; off++) begin
        do_write(word + off, align_to_lane(HSIZE_BYTE, word + off, 32'hA0 + off), HSIZE_BYTE);
        do_read(word);
      end

      // One halfword at offset 0 and 2
      for(int off = 0; off < 4; off += 2) begin
        do_write(word + off, align_to_lane(HSIZE_HALF, word + off, 32'hBEE0 + off), HSIZE_HALF);
        do_read(word);
      end
    end
  endtask: run_scenario

endclass: narrow_write_test


// 2.4 HPROT to PPROT mapping: HPROT[1:0] = 0..3, HPROT[3:2] changes at every value
class prot_mapping_test extends base_test;
  `uvm_component_utils(prot_mapping_test)

  function new(string name="prot_mapping_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    addr_t addr;
    int    hprot;
    int    idx;

    for(int hi = 0; hi < 4; hi++)
      for(int lo = 0; lo < 4; lo++) begin
        hprot = (hi << 2) | lo;
        idx   = (hi * 4 + lo) % NUM_SLAVES;     // spread over the slaves
        addr  = SLAVE_ABASE[idx] + 32'h060;
        do_write(addr, 32'hF000_0000 | hprot, HSIZE_WORD, hprot);
        do_read(addr, HSIZE_WORD, HBURST_SINGLE, hprot);
      end
  endtask: run_scenario

endclass: prot_mapping_test
