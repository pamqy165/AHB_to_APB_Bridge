/** Address outside of all slaves -> ERROR, no APB transfer, bridge recovers */
class unmapped_test extends base_test;
  `uvm_component_utils(unmapped_test)

  function new(string name="unmapped_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction: new

  virtual task test_body();
    ahb_unmapped_seq seq = ahb_unmapped_seq::type_id::create("seq");
    seq.start(env_h.ahb_agt.sequencer);
  endtask: test_body

endclass: unmapped_test
