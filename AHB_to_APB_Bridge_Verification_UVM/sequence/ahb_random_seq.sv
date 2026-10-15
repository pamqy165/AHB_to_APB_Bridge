/** Constrained random: transfer type / size / burst / address / IDLE cycles from ahb_transaction.
    Most addresses are in a small window of every slave so that reads hit the written data. */
class ahb_random_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_random_seq)

  int unsigned num_xact       = 100;
  bit          narrow_addr    = 1;     // 1: addresses are mostly in the first 128 bytes of a slave
  bit          allow_unmapped = 1;
  bit          allow_burst    = 1;

  function new(string name="ahb_random_seq");
    super.new(name);
  endfunction: new

  virtual task body();
    repeat(num_xact) begin
      ahb_transaction xact = ahb_transaction::type_id::create("xact");
      start_item(xact);
      if(!xact.randomize() with {
           narrow_addr      -> addr[SLAVE_ABITS-1:7] dist {0 := 8, [1:31] :/ 2};
           !allow_unmapped  -> unmapped == 0;
           !allow_burst     -> burst_type == HBURST_SINGLE;
         })
        `uvm_fatal(get_type_name(),"Randomize failed")
      finish_item(xact);
    end
  endtask: body

endclass: ahb_random_seq
