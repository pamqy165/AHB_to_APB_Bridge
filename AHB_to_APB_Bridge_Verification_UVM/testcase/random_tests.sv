// Group 6: Random and regression (VPlan 6.1 - 6.2). 6.3 - 6.8 are assertions, not tests.
// The transactions are random but legal (constraints of ahb_transaction): about 90% of the addresses are
// inside a slave region and 10% outside. Run these tests with several seeds (run_times in regress.cfg).

// 6.1 Random mixed traffic, every transaction is completed before the next one is sent
class random_test extends base_test;
  `uvm_component_utils(random_test)

  function new(string name="random_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  virtual task run_scenario();
    do_random(200, 0);
  endtask: run_scenario

endclass: random_test


// 6.2 Random wait states and error addresses of the slaves, with random back-to-back traffic
class random_cfg_test extends base_test;
  `uvm_component_utils(random_cfg_test)

  function new(string name="random_cfg_test", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  // New values at every run (they depend on the seed). wait_states stays far below the limit of check_cfg()
  virtual function void configure_cfg();
    foreach(cfg.apb_cfg_h[idx]) begin
      cfg.apb_cfg_h[idx].wait_states = $urandom_range(8, 0);
      cfg.apb_cfg_h[idx].err_addr_en = $urandom_range(1, 0);
      cfg.apb_cfg_h[idx].err_addr    = $urandom_range(4095, 0);
      cfg.apb_cfg_h[idx].err_mask    = 12'hFFC << $urandom_range(6, 0);   // error window from 4 to 256 bytes
    end
  endfunction: configure_cfg

  virtual task run_scenario();
    do_random(500, 1);
  endtask: run_scenario

endclass: random_cfg_test
