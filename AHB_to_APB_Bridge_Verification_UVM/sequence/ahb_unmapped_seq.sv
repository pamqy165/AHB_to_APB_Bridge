/** Address outside of all slaves -> ERROR, then valid transfers to check the recovery */
class ahb_unmapped_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_unmapped_seq)

  function new(string name="ahb_unmapped_seq");
    super.new(name);
  endfunction: new

  virtual task body();
    addr_t bad_addr[] = '{32'h0000_0000, 32'h7FFF_F000, 32'h8000_4000,
                          32'h9000_0000, 32'hFFFF_FFFC};

    foreach(bad_addr[idx]) begin
      do_read (bad_addr[idx], HSIZE_WORD);
      do_write(bad_addr[idx], HSIZE_WORD, 32'hBAD0_BAD0);
      do_write(bad_addr[idx], HSIZE_BYTE, 32'h0000_00BA);

      /** Recovery: the bridge must still work */
      do_write(SLAVE_ABASE[0] + 32'h20, HSIZE_WORD, 32'h600D_0000 + idx);
      do_read (SLAVE_ABASE[0] + 32'h20, HSIZE_WORD);
    end
  endtask: body

endclass: ahb_unmapped_seq
