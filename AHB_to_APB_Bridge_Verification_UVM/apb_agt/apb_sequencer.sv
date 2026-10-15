/** The APB agent is a reactive slave (behavior is set by apb_cfg),
    the sequencer is kept only to have the same agent structure as ahb_agent */
class apb_sequencer extends uvm_sequencer #(apb_transaction);
  `uvm_component_utils(apb_sequencer)

  local string msg = "[APB_VIP][APB_SEQUENCER]";

  function new(string name="apb_sequencer", uvm_component parent);
    super.new(name,parent);
  endfunction: new

endclass: apb_sequencer
