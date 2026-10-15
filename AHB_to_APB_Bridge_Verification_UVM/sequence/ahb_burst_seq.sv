/** All burst types x all sizes x all slaves: write burst then read the same burst.
    Start address is random (aligned) so WRAP bursts start in the middle of the wrap window. */
class ahb_burst_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_burst_seq)

  function new(string name="ahb_burst_seq");
    super.new(name);
  endfunction: new

  virtual task body();
    hburst_e burst_list[] = '{HBURST_SINGLE, HBURST_INCR, HBURST_INCR4, HBURST_WRAP4,
                              HBURST_INCR8,  HBURST_WRAP8, HBURST_INCR16, HBURST_WRAP16};
    hsize_e  size_list[]  = '{HSIZE_BYTE, HSIZE_HALF, HSIZE_WORD};

    for(int slave_idx = 0; slave_idx < NUM_SLAVES; slave_idx++)
      foreach(size_list[size_idx])
        foreach(burst_list[burst_idx]) begin
          /** Offset 0x100..0x2BF: no error address, no 1KB crossing (max 16 x 4 bytes) */
          addr_t       start_a = SLAVE_ABASE[slave_idx] + 32'h100 + $urandom_range(0, 32'h1BF);
          int unsigned len     = $urandom_range(1, 16);

          start_a = start_a & ~((addr_t'(1) << size_list[size_idx]) - 1);
          do_burst(start_a, 1'b1, size_list[size_idx], burst_list[burst_idx], len);
          do_burst(start_a, 1'b0, size_list[size_idx], burst_list[burst_idx], len);
        end
  endtask: body

endclass: ahb_burst_seq
