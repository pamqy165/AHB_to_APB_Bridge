// Base class of every AHB sequence.
// The driver does not raise objections: the test holds the objection until its sequences are finished.
// A sequence is finished when ALL its transactions are completed on the bus, so after body() this class
// waits for one response per transaction (the driver returns it when the last beat is done).
// Derived sequences call send() for every transaction. make_read() and make_write() create one legal
// transaction, so every derived sequence builds its transactions in the same way.
class ahb_base_sequence extends uvm_sequence #(ahb_transaction);
  `uvm_object_utils(ahb_base_sequence)

  local int unsigned outstanding;       // transactions sent but not completed yet

  function new(string name="ahb_base_sequence");
    super.new(name);
  endfunction: new

  // Many responses can wait in the queue before get_response() is called: no limit
  virtual task pre_start();
    set_response_queue_depth(-1);
  endtask: pre_start

  // Send one transaction. It returns when the driver has taken it, not when it is completed on the bus,
  // so the next transaction can be sent without waiting.
  protected task send(ahb_transaction xact);
    start_item(xact);
    finish_item(xact);
    outstanding++;
  endtask: send

  // Wait until every transaction which was sent is completed on the bus
  protected task wait_all_done();
    ahb_transaction rsp;
    while(outstanding > 0) begin
      get_response(rsp);
      outstanding--;
    end
  endtask: wait_all_done

  // Called by UVM right after body()
  virtual task post_start();
    wait_all_done();
  endtask: post_start

  // Create one legal transaction (single beat or burst).
  //   kind        : READ or WRITE
  //   start_addr  : address of the first beat (inside a slave region or not)
  //   hsize,hburst: transfer size and burst type
  //   hprot       : HPROT value, negative = random
  //   incr_beats  : number of beats (1..16) of an HBURST_INCR burst, 0 = random. Ignored by the other burst types
  // Everything else is random but legal.
  protected function ahb_transaction make_xact(ahb_transaction::xact_type_enum kind, addr_t start_addr,
                                               hsize_e hsize, hburst_e hburst,
                                               int hprot, int unsigned incr_beats);
    ahb_transaction xact = ahb_transaction::type_id::create("xact");

    if(!xact.randomize() with { xact_type  == kind;
                                addr       == start_addr;
                                xfer_size  == hsize;
                                burst_type == hburst;
                                if(hprot >= 0) prot == hprot[3:0];
                                if(hburst == HBURST_INCR && incr_beats > 0) num_beats == incr_beats; })
      `uvm_fatal(get_type_name(), $sformatf("Cannot randomize a %s transaction (addr = 0x%08h, size = %s, burst = %s)",
        kind.name(), start_addr, hsize.name(), hburst.name()))
    return xact;
  endfunction: make_xact

  // rdata : data of every beat. Empty = random data, otherwise it must have one word per beat
  protected function ahb_transaction make_read(addr_t start_addr,
                                               hsize_e hsize = HSIZE_WORD, hburst_e hburst = HBURST_SINGLE,
                                               int hprot = -1, int unsigned incr_beats = 0);
    return make_xact(ahb_transaction::READ, start_addr, hsize, hburst, hprot, incr_beats);
  endfunction: make_read

  // wdata : data of every beat. Empty = random data, otherwise it must have one word per beat
  protected function ahb_transaction make_write(addr_t start_addr, hsize_e hsize, hburst_e hburst,
                                                data_t wdata[],
                                                int hprot = -1, int unsigned incr_beats = 0);
    ahb_transaction xact = make_xact(ahb_transaction::WRITE, start_addr, hsize, hburst, hprot, incr_beats);

    if(wdata.size() > 0) begin
      if(wdata.size() != xact.num_beats)
        `uvm_fatal(get_type_name(), $sformatf("wdata has %0d word(s) but the burst has %0d beat(s)",
          wdata.size(), xact.num_beats))
      xact.wdata = wdata;
    end
    return xact;
  endfunction: make_write

endclass: ahb_base_sequence
