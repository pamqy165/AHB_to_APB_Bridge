/** Transfer to the PSLVERR address of every slave (from apb_cfg), read / write, all sizes.
    The test can pass its env_cfg, otherwise the default one is used. */
class ahb_slverr_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_slverr_seq)

  env_cfg cfg;

  function new(string name="ahb_slverr_seq");
    super.new(name);
  endfunction: new

  virtual task body();
    if(cfg == null) cfg = env_cfg::type_id::create("default_env_cfg");

    for(int slave_idx = 0; slave_idx < NUM_SLAVES; slave_idx++) begin
      addr_t err_a  = SLAVE_ABASE[slave_idx] + cfg.apb_cfg_h[slave_idx].err_addr;
      addr_t good_a = (cfg.apb_cfg_h[slave_idx].err_addr >= 4) ? err_a - 4 : err_a + 4;

      /** Word, halfword, byte inside the error word */
      do_read (err_a,     HSIZE_WORD);
      do_write(err_a,     HSIZE_WORD, 32'hBAD0_BAD0);
      do_read (err_a,     HSIZE_WORD);          // write must not be committed
      do_read (err_a + 1, HSIZE_BYTE);
      do_write(err_a + 2, HSIZE_HALF, 32'h0000_BAD1);

      /** Neighbor word is OKAY, transfer after an error must work */
      do_write(good_a, HSIZE_WORD, 32'h600D_0000 + slave_idx);
      do_read (good_a, HSIZE_WORD);
    end
  endtask: body

endclass: ahb_slverr_seq
