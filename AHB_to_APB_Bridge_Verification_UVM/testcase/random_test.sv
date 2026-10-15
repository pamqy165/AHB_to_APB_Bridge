/** Constrained random. +NUM_XACT=<n> changes the number of transfers (default 200) */
class random_test extends base_test;
  `uvm_component_utils(random_test)

  function new(string name="random_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction: new

  virtual task test_body();
    ahb_random_seq seq_narrow = ahb_random_seq::type_id::create("seq_narrow");
    ahb_random_seq seq_wide   = ahb_random_seq::type_id::create("seq_wide");
    int unsigned   num_xact   = 200;

    void'($value$plusargs("NUM_XACT=%d", num_xact));

    /** Small window: reads hit the written data */
    seq_narrow.num_xact = num_xact;
    seq_narrow.start(env_h.ahb_agt.sequencer);

    /** Whole slave, single transfers only */
    seq_wide.num_xact    = num_xact;
    seq_wide.narrow_addr = 0;
    seq_wide.allow_burst = 0;
    seq_wide.start(env_h.ahb_agt.sequencer);
  endtask: test_body

endclass: random_test
