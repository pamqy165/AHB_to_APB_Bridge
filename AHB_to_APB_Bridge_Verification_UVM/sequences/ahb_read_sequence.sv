// Read one transaction (a single beat or a burst) starting at start_addr.
//   hsize, hburst : transfer size and burst type
// Everything else (protection bits, number of beats of an INCR burst) is random but legal.
class ahb_read_sequence extends ahb_base_sequence;
  `uvm_object_utils(ahb_read_sequence)

  addr_t    start_addr;
  hsize_e   hsize  = HSIZE_WORD;
  hburst_e  hburst = HBURST_SINGLE;

  function new(string name="ahb_read_sequence");
    super.new(name);
  endfunction: new

  virtual task body();
    ahb_transaction xact = ahb_transaction::type_id::create("xact");

    if(!xact.randomize() with { xact_type  == ahb_transaction::READ;
                                addr       == start_addr;
                                xfer_size  == hsize;
                                burst_type == hburst; })
      `uvm_fatal(get_type_name(), $sformatf("Cannot randomize a read transaction (addr=0x%08h)", start_addr))

    send(xact);
  endtask: body

endclass: ahb_read_sequence
