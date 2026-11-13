// Read one transaction (a single beat or a burst) starting at start_addr.
//   hsize, hburst : transfer size and burst type
//   hprot         : HPROT value. Negative = random
//   incr_beats    : number of beats (1..16) of an HBURST_INCR burst. 0 = random
// Everything else is random but legal.
class ahb_read_sequence extends ahb_base_sequence;
  `uvm_object_utils(ahb_read_sequence)

  addr_t        start_addr;
  hsize_e       hsize      = HSIZE_WORD;
  hburst_e      hburst     = HBURST_SINGLE;
  int           hprot      = -1;
  int unsigned  incr_beats = 0;

  function new(string name="ahb_read_sequence");
    super.new(name);
  endfunction: new

  virtual task body();
    send(make_read(start_addr, hsize, hburst, hprot, incr_beats));
  endtask: body

endclass: ahb_read_sequence
