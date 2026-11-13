// Send num_xacts random transactions. Every field is random but legal (see the constraints of ahb_transaction):
// read or write, size, burst type, HPROT, data, and an address inside a slave region (about 90%) or outside (about 10%).
//   num_xacts    : number of transactions
//   back_to_back : 1 = transactions are sent without waiting for each other, so there is no IDLE cycle between them
//                  0 = wait until each transaction is completed before sending the next one
class ahb_random_sequence extends ahb_base_sequence;
  `uvm_object_utils(ahb_random_sequence)

  int unsigned num_xacts    = 100;
  bit          back_to_back = 1;

  function new(string name="ahb_random_sequence");
    super.new(name);
  endfunction: new

  virtual task body();
    repeat(num_xacts) begin
      ahb_transaction xact = ahb_transaction::type_id::create("xact");

      if(!xact.randomize())
        `uvm_fatal(get_type_name(), "Cannot randomize a transaction")
      send(xact);
      if(!back_to_back) wait_all_done();
    end
  endtask: body

endclass: ahb_random_sequence
