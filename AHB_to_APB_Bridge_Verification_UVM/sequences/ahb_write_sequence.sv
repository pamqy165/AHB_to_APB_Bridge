// Write one transaction (a single beat or a burst) starting at start_addr.
//   hsize, hburst : transfer size and burst type
//   hprot         : HPROT value. Negative = random
//   incr_beats    : number of beats (1..16) of an HBURST_INCR burst. 0 = random
//   wdata_list    : data of every beat (optional). Empty = random data
// Everything else is random but legal.
class ahb_write_sequence extends ahb_base_sequence;
  `uvm_object_utils(ahb_write_sequence)

  addr_t        start_addr;
  hsize_e       hsize      = HSIZE_WORD;
  hburst_e      hburst     = HBURST_SINGLE;
  int           hprot      = -1;
  int unsigned  incr_beats = 0;
  data_t        wdata_list[];

  function new(string name="ahb_write_sequence");
    super.new(name);
  endfunction: new

  virtual task body();
    send(make_write(start_addr, hsize, hburst, wdata_list, hprot, incr_beats));
  endtask: body

endclass: ahb_write_sequence
