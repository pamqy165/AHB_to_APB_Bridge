/** Word write / read back on all 4 slaves */
class all_slaves_test extends base_test;
  `uvm_component_utils(all_slaves_test)

  function new(string name="all_slaves_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction: new

  virtual task test_body();
    ahb_all_slaves_seq seq = ahb_all_slaves_seq::type_id::create("seq");
    seq.start(env_h.ahb_agt.sequencer);
  endtask: test_body

endclass: all_slaves_test
