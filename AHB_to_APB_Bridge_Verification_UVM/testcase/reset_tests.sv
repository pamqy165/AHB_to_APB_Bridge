// Group 1: Reset and initial state (VPlan 1.1)

// 1.1 Output values during and after reset
class reset_default_test extends base_test;
  `uvm_component_utils(reset_default_test)

  function new(string name="reset_default_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    int unsigned low_cnt = 0;

    // The first clock edge is skipped: the DUT may not be reset yet
    @(ahb_vif.mon_cb);
    @(ahb_vif.mon_cb);
    while(ahb_vif.mon_cb.HRESETn === 1'b0) begin
      check_idle_outputs("during reset");
      low_cnt++;
      @(ahb_vif.mon_cb);
    end
    if(low_cnt == 0)
      `uvm_error(get_type_name(), "Reset was not observed")

    // Reset is released: the outputs stay idle until the first transfer
    idle_cycles(2);
    check_idle_outputs("after reset");

    // The first transfers after reset work as usual
    do_read(SLAVE_ABASE[0] + 32'h008);
    do_write(SLAVE_ABASE[1] + 32'h010, 32'h1234_5678);
    do_read(SLAVE_ABASE[1] + 32'h010);
  endtask: run_scenario

endclass: reset_default_test

// 1.2 Reset on the fly: while a read waits for PREADY, in the middle of a write burst, during an ERROR response
class reset_on_fly_test extends base_test;
  `uvm_component_utils(reset_on_fly_test)

  function new(string name="reset_on_fly_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual function void configure_cfg();
    cfg.apb_cfg_h[1].wait_states = 20;     // long ACCESS phase: the reset lands inside it
    cfg.apb_cfg_h[2].err_addr_en = 1;      // slave 2 answers PSLVERR at offset 0x040
    cfg.apb_cfg_h[2].err_addr    = 12'h040;
  endfunction: configure_cfg

  // Wait until slave idx waits for PREADY in its (done_cnt + 1)-th transfer
  local task wait_in_access(int idx, int unsigned done_cnt);
    int unsigned done = 0;
    repeat(500) begin
      @(apb_vif[idx].mon_cb);
      if(apb_vif[idx].mon_cb.PSEL === 1'b1 && apb_vif[idx].mon_cb.PENABLE === 1'b1) begin
        if(apb_vif[idx].mon_cb.PREADY === 1'b1) done++;
        else if(done == done_cnt) return;
      end
    end
    `uvm_error(get_type_name(), "The expected state was not reached, the reset is not in the right place")
  endtask: wait_in_access

  // Wait for the first cycle of an ERROR response
  local task wait_error_response();
    repeat(200) begin
      @(ahb_vif.mon_cb);
      if(ahb_vif.mon_cb.HRESP === 1'b1) return;
    end
    `uvm_error(get_type_name(), "No ERROR response was seen, the reset is not in the right place")
  endtask: wait_error_response

  // After a reset: clear the scoreboard, check the outputs, then prove that the bridge works
  local task recover();
    env_h.sb.flush_pending();
    idle_cycles(2);
    check_idle_outputs("after reset in the middle of a test");
    do_read(SLAVE_ABASE[0] + 32'h008);
    do_write(SLAVE_ABASE[3] + 32'h010, 32'h1234_5678);
    do_read(SLAVE_ABASE[3] + 32'h010);
  endtask: recover

  virtual task run_scenario();
    data_t wdata[];
    make_data(8, 32'hAB00_0000, wdata);

    // 1. Reset while a read waits for PREADY
    fork
      do_read(SLAVE_ABASE[1] + 32'h010);
      begin wait_in_access(1, 0); do_reset(3); end
    join
    recover();

    // 2. Reset in the middle of a write burst: the first beat is done, the second one waits for PREADY
    fork
      do_write_burst(SLAVE_ABASE[1] + 32'h100, HSIZE_WORD, HBURST_INCR8, wdata);
      begin wait_in_access(1, 1); do_reset(3); end
    join
    recover();
    // Read the burst back: only the first word may have changed
    do_read(SLAVE_ABASE[1] + 32'h100, HSIZE_WORD, HBURST_INCR8);

    // 3. Reset during the ERROR response
    fork
      do_read(SLAVE_ABASE[2] + 32'h040);
      begin wait_error_response(); do_reset(3); end
    join
    recover();
  endtask: run_scenario

endclass: reset_on_fly_test
