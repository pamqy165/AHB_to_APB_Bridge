/** Back-to-back transfers (driver pipelines the items) */
class b2b_test extends base_test;
  `uvm_component_utils(b2b_test)

  function new(string name="b2b_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction: new

  virtual function void configure_cfg();
    cfg.ahb_cfg_h.back_to_back = 1;
  endfunction: configure_cfg

  virtual task test_body();
    ahb_b2b_seq seq = ahb_b2b_seq::type_id::create("seq");
    seq.start(env_h.ahb_agt.sequencer);
  endtask: test_body

endclass: b2b_test
