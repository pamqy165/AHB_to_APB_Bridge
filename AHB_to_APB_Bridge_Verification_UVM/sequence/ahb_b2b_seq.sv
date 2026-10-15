/** Back-to-back transfers without IDLE between them (ahb_cfg.back_to_back = 1) */
class ahb_b2b_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_b2b_seq)

  function new(string name="ahb_b2b_seq");
    super.new(name);
  endfunction: new

  virtual task body();
    addr_t s0 = SLAVE_ABASE[0];
    addr_t s1 = SLAVE_ABASE[1];
    addr_t s2 = SLAVE_ABASE[2];
    addr_t s3 = SLAVE_ABASE[3];

    /** W W R R across two slaves */
    do_write(s0 + 32'h34, HSIZE_WORD, 32'hA0A0_0001);
    do_write(s1 + 32'h34, HSIZE_WORD, 32'hB0B0_0002);
    do_read (s0 + 32'h34);
    do_read (s1 + 32'h34);

    /** W R R W */
    do_write(s3 + 32'h38, HSIZE_WORD, 32'hC0C0_0003);
    do_read (s3 + 32'h38);
    do_read (s2 + 32'h38);
    do_write(s2 + 32'h38, HSIZE_WORD, 32'hD0D0_0004);

    /** Error read, then valid write / read to the same address */
    do_read (32'h9000_0000);
    do_write(s0 + 32'h40, HSIZE_WORD, 32'hE0E0_0005);
    do_read (s0 + 32'h40);

    /** Valid write, error write (must not change memory), valid read back */
    do_write(s0 + 32'h44, HSIZE_WORD, 32'hF0F0_0006);
    do_write(s2 + 32'h10, HSIZE_WORD, 32'hBAD0_BAD0);
    do_read (s0 + 32'h44);

    /** Mixed sizes, one after another */
    do_write(s1 + 32'h60, HSIZE_WORD, 32'h0123_4567);
    do_write(s1 + 32'h61, HSIZE_BYTE, 32'h0000_00AB);
    do_write(s1 + 32'h62, HSIZE_HALF, 32'h0000_CDEF);
    do_read (s1 + 32'h60);
    do_read (s1 + 32'h61, HSIZE_BYTE);
    do_read (s1 + 32'h62, HSIZE_HALF);

    /** With IDLE cycles inserted between transfers */
    do_write(s2 + 32'h70, HSIZE_WORD, 32'h1357_9BDF, 1);
    do_read (s2 + 32'h70, HSIZE_WORD, 2);
    do_read (s2 + 32'h70, HSIZE_WORD, 5);
  endtask: body

endclass: ahb_b2b_seq
