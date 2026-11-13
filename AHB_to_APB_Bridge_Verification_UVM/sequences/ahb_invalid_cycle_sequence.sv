// Send invalid bus cycles with an address inside a slave region: HTRANS = IDLE, HTRANS = BUSY,
// or HSEL = 0 with HTRANS = NONSEQ. The bridge must ignore them and start nothing on APB.
//   start_addr : address driven during the cycles (mapped or unmapped)
//   cycle_type : CYCLE_IDLE, CYCLE_BUSY or CYCLE_HSEL_LOW
//   num_cycles : number of cycles sent one after another
// HWRITE and HSIZE are random: a bridge which wrongly accepts the cycle would start a read or a write on APB.
class ahb_invalid_cycle_sequence extends ahb_base_sequence;
  `uvm_object_utils(ahb_invalid_cycle_sequence)

  addr_t                        start_addr;
  ahb_transaction::cycle_type_e cycle_type = ahb_transaction::CYCLE_IDLE;
  int unsigned                  num_cycles = 1;

  function new(string name="ahb_invalid_cycle_sequence");
    super.new(name);
  endfunction: new

  virtual task body();
    if(cycle_type == ahb_transaction::CYCLE_VALID)
      `uvm_fatal(get_type_name(), "cycle_type must be CYCLE_IDLE, CYCLE_BUSY or CYCLE_HSEL_LOW")

    repeat(num_cycles) begin
      ahb_transaction xact = ahb_transaction::type_id::create("xact");

      if(!xact.randomize() with { addr       == start_addr;
                                  burst_type == HBURST_SINGLE; })
        `uvm_fatal(get_type_name(), $sformatf("Cannot randomize an invalid cycle (addr = 0x%08h)", start_addr))
      xact.cycle_type = cycle_type;
      send(xact);
    end
  endtask: body

endclass: ahb_invalid_cycle_sequence
