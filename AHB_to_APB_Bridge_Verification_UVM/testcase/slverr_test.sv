/** PSLVERR from the slaves -> AHB ERROR response */
class slverr_test extends base_test;
  `uvm_component_utils(slverr_test)

  function new(string name="slverr_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction: new

  virtual task test_body();
    ahb_slverr_seq seq = ahb_slverr_seq::type_id::create("seq");
    seq.cfg = cfg;
    seq.start(env_h.ahb_agt.sequencer);
  endtask: test_body

endclass: slverr_test
