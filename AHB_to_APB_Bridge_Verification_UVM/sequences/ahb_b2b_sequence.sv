// Send a list of transactions in one run, without waiting for each one to complete.
// The driver issues them one after another, so there is no IDLE cycle between two transactions.
// Usage: create the sequence, call add_read() / add_write() / add_write_single() in the order wanted,
// then start it. The sequence finishes when the last transaction is completed on the bus.
//   hprot      : HPROT value. Negative = random
//   incr_beats : number of beats (1..16) of an HBURST_INCR burst. 0 = random
class ahb_b2b_sequence extends ahb_base_sequence;
  `uvm_object_utils(ahb_b2b_sequence)

  local ahb_transaction xact_list[$];

  function new(string name="ahb_b2b_sequence");
    super.new(name);
  endfunction: new

  // Append a read (a single beat or a burst)
  function void add_read(addr_t start_addr, hsize_e hsize = HSIZE_WORD, hburst_e hburst = HBURST_SINGLE,
                         int hprot = -1, int unsigned incr_beats = 0);
    xact_list.push_back(make_read(start_addr, hsize, hburst, hprot, incr_beats));
  endfunction: add_read

  // Append a write (a single beat or a burst). wdata: data of every beat, empty = random data
  function void add_write(addr_t start_addr, hsize_e hsize, hburst_e hburst, data_t wdata[],
                          int hprot = -1, int unsigned incr_beats = 0);
    xact_list.push_back(make_write(start_addr, hsize, hburst, wdata, hprot, incr_beats));
  endfunction: add_write

  // Append a single-beat write of one word
  function void add_write_single(addr_t start_addr, data_t data, hsize_e hsize = HSIZE_WORD, int hprot = -1);
    data_t wdata[] = new[1];
    wdata[0] = data;
    xact_list.push_back(make_write(start_addr, hsize, HBURST_SINGLE, wdata, hprot));
  endfunction: add_write_single

  virtual task body();
    if(xact_list.size() == 0)
      `uvm_warning(get_type_name(), "The transaction list is empty, nothing is sent")
    foreach(xact_list[idx]) send(xact_list[idx]);
  endtask: body

endclass: ahb_b2b_sequence
