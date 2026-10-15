/** One item at a time (driver waits the end of an item before getting a new one) */
class no_b2b_test extends base_test;
  `uvm_component_utils(no_b2b_test)

  function new(string name="no_b2b_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction: new

  virtual function void configure_cfg();
    cfg.ahb_cfg_h.back_to_back = 0;
  endfunction: configure_cfg

  virtual task test_body();
    ahb_size_seq       size_seq = ahb_size_seq::type_id::create("size_seq");
    ahb_all_slaves_seq all_seq  = ahb_all_slaves_seq::type_id::create("all_seq");
    size_seq.start(env_h.ahb_agt.sequencer);
    all_seq.start(env_h.ahb_agt.sequencer);
  endtask: test_body

endclass: no_b2b_test
