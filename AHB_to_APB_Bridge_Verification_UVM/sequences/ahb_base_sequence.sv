// Base class of every AHB sequence.
// The driver does not raise objections: the test holds the objection until its sequences are finished.
// A sequence is finished when ALL its transactions are completed on the bus, so after body() this class
// waits for one response per transaction (the driver returns it when the last beat is done).
// Derived sequences only call send() for every transaction.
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
  virtual task post_body();
    wait_all_done();
  endtask: post_body

endclass: ahb_base_sequence
