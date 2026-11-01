// Read test: only reads, so the data comes from the initial content of the slaves (apb_cfg.get_init_data).
//   1. a word of every slave
//   2. narrow reads (byte, halfword): the scoreboard only checks the byte lanes of the transfer
//   3. read bursts
//   4. error responses: PSLVERR of a slave (configured in configure_cfg) and an address which no slave owns
class read_test extends base_test;
  `uvm_component_utils(read_test)

  function new(string name="read_test", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  // Configure the APB slaves of this test: wait states, and which slave answers PSLVERR at which word
  virtual function void configure_cfg();
    foreach(cfg.apb_cfg_h[idx])
      cfg.apb_cfg_h[idx].wait_states = idx;       // slave 0..3 answer with 0..3 wait states

    cfg.apb_cfg_h[0].err_addr_en = 1;             // slave 0: PSLVERR on the word at offset 0xFFC
    cfg.apb_cfg_h[0].err_addr    = 12'hFFC;
    cfg.apb_cfg_h[2].err_addr_en = 1;             // slave 2: PSLVERR on the word at offset 0x010
    cfg.apb_cfg_h[2].err_addr    = 12'h010;
  endfunction: configure_cfg                      // slave 1 and 3: no error (the default)

  virtual task run_scenario();
    // 1. Word read of every slave (offset 0x008, init data = 0xA5<slave_idx>_0002)
    for(int idx = 0; idx < NUM_SLAVES; idx++)
      do_read(SLAVE_ABASE[idx] + 32'h008);

    // 2. Narrow reads
    do_read(SLAVE_ABASE[0] + 32'h00D, HSIZE_BYTE);
    do_read(SLAVE_ABASE[1] + 32'h012, HSIZE_HALF);

    // 3. Read bursts
    do_read(SLAVE_ABASE[2] + 32'h040, HSIZE_WORD, HBURST_INCR4);
    do_read(SLAVE_ABASE[3] + 32'h048, HSIZE_WORD, HBURST_WRAP4);
    do_read(SLAVE_ABASE[0] + 32'h100, HSIZE_WORD, HBURST_INCR);

    // 4. Error responses
    do_read(SLAVE_ABASE[0] + 32'hFFC);      // PSLVERR of slave 0
    do_read(SLAVE_ABASE[2] + 32'h010);      // PSLVERR of slave 2
    do_read(32'h9000_0000);                 // no slave owns this address
  endtask: run_scenario

endclass: read_test
