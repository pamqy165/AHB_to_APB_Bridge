/** Byte / halfword / word at every offset: PSTRB generation and byte lane of HRDATA */
class ahb_size_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_size_seq)

  function new(string name="ahb_size_seq");
    super.new(name);
  endfunction: new

  virtual task body();
    for(int slave_idx = 0; slave_idx < NUM_SLAVES; slave_idx++) begin
      addr_t base = SLAVE_ABASE[slave_idx] + 32'h100;

      do_write(base, HSIZE_WORD, 32'h1122_3344);
      do_read (base, HSIZE_WORD);

      /** Byte: 4 offsets */
      for(int off = 0; off < 4; off++) begin
        do_write(base + off, HSIZE_BYTE, 32'hA0 + off);
        do_read (base,       HSIZE_WORD);
        do_read (base + off, HSIZE_BYTE);
      end

      /** Halfword: lower and upper */
      for(int off = 0; off < 4; off += 2) begin
        do_write(base + off, HSIZE_HALF, 32'hC0DE + off);
        do_read (base,       HSIZE_WORD);
        do_read (base + off, HSIZE_HALF);
      end
    end
  endtask: body

endclass: ahb_size_seq
