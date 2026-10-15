/** Word write / read back on every slave, several offsets (avoid the error addresses) */
class ahb_all_slaves_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_all_slaves_seq)

  function new(string name="ahb_all_slaves_seq");
    super.new(name);
  endfunction: new

  virtual task body();
    addr_t offsets[] = '{32'h000, 32'h004, 32'h7FC, 32'hFF8};

    for(int slave_idx = 0; slave_idx < NUM_SLAVES; slave_idx++)
      foreach(offsets[off_idx])
        do_write_rnd(SLAVE_ABASE[slave_idx] + offsets[off_idx]);

    for(int slave_idx = 0; slave_idx < NUM_SLAVES; slave_idx++)
      foreach(offsets[off_idx])
        do_read(SLAVE_ABASE[slave_idx] + offsets[off_idx]);
  endtask: body

endclass: ahb_all_slaves_seq
