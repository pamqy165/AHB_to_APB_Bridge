/** Byte / halfword / word access at every offset (PSTRB, byte lane) */
class size_test extends base_test;
  `uvm_component_utils(size_test)

  function new(string name="size_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction: new

  virtual task test_body();
    ahb_size_seq seq = ahb_size_seq::type_id::create("seq");
    seq.start(env_h.ahb_agt.sequencer);
  endtask: test_body

endclass: size_test
