/** Different wait states on every slave: 0 / 3 / 1 / 0..5 cycles */
class wait_state_test extends base_test;
  `uvm_component_utils(wait_state_test)

  function new(string name="wait_state_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction: new

  virtual function void configure_cfg();
    cfg.apb_cfg_h[0].min_wait = 0;  cfg.apb_cfg_h[0].max_wait = 0;
    cfg.apb_cfg_h[1].min_wait = 3;  cfg.apb_cfg_h[1].max_wait = 3;
    cfg.apb_cfg_h[2].min_wait = 1;  cfg.apb_cfg_h[2].max_wait = 1;
    cfg.apb_cfg_h[3].min_wait = 0;  cfg.apb_cfg_h[3].max_wait = 5;
  endfunction: configure_cfg

  virtual task test_body();
    ahb_all_slaves_seq all_seq  = ahb_all_slaves_seq::type_id::create("all_seq");
    ahb_size_seq       size_seq = ahb_size_seq::type_id::create("size_seq");
    ahb_random_seq     rnd_seq  = ahb_random_seq::type_id::create("rnd_seq");
    rnd_seq.num_xact = 200;
    all_seq.start(env_h.ahb_agt.sequencer);
    size_seq.start(env_h.ahb_agt.sequencer);
    rnd_seq.start(env_h.ahb_agt.sequencer);
  endtask: test_body

endclass: wait_state_test
