/** INCR / WRAP bursts, all sizes, all slaves */
class burst_test extends base_test;
  `uvm_component_utils(burst_test)

  function new(string name="burst_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction: new

  virtual task test_body();
    ahb_burst_seq seq = ahb_burst_seq::type_id::create("seq");
    seq.start(env_h.ahb_agt.sequencer);
  endtask: test_body

endclass: burst_test
