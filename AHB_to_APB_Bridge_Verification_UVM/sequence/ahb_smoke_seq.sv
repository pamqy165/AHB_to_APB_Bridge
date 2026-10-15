/** Smoke: one write and one read back on slave 0 */
class ahb_smoke_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_smoke_seq)

  function new(string name="ahb_smoke_seq");
    super.new(name);
  endfunction: new

  virtual task body();
    do_write(SLAVE_ABASE[0] + 32'h4, HSIZE_WORD, 32'hAAAA_0001);
    do_read (SLAVE_ABASE[0] + 32'h4, HSIZE_WORD);
  endtask: body

endclass: ahb_smoke_seq
