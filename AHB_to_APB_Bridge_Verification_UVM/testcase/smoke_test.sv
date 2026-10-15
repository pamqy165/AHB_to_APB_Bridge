/** One write + one read on slave 0 */
class smoke_test extends base_test;
  `uvm_component_utils(smoke_test)

  function new(string name="smoke_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction: new

  virtual task test_body();
    ahb_smoke_seq seq = ahb_smoke_seq::type_id::create("seq");
    seq.start(env_h.ahb_agt.sequencer);
  endtask: test_body

endclass: smoke_test
