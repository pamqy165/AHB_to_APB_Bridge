// Write one transaction (a single beat or a burst) starting at start_addr.
//   hsize, hburst : transfer size and burst type
//   wdata_list    : data of every beat (optional). Empty = random data
// Everything else (protection bits, number of beats of an INCR burst) is random but legal.
class ahb_write_sequence extends ahb_base_sequence;
  `uvm_object_utils(ahb_write_sequence)

  addr_t    start_addr;
  hsize_e   hsize  = HSIZE_WORD;
  hburst_e  hburst = HBURST_SINGLE;
  data_t    wdata_list[];

  function new(string name="ahb_write_sequence");
    super.new(name);
  endfunction: new

  virtual task body();
    ahb_transaction xact = ahb_transaction::type_id::create("xact");

    if(!xact.randomize() with { xact_type  == ahb_transaction::WRITE;
                                addr       == start_addr;
                                xfer_size  == hsize;
                                burst_type == hburst; })
      `uvm_fatal(get_type_name(), $sformatf("Cannot randomize a write transaction (addr=0x%08h)", start_addr))

    if(wdata_list.size() > 0) begin
      if(wdata_list.size() != xact.num_beats)
        `uvm_fatal(get_type_name(), $sformatf("wdata_list has %0d word(s) but the burst has %0d beat(s)",
          wdata_list.size(), xact.num_beats))
      xact.wdata = wdata_list;
    end

    send(xact);
  endtask: body

endclass: ahb_write_sequence
