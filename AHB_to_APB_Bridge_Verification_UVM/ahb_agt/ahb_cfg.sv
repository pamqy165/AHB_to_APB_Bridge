class ahb_cfg extends uvm_object;

  uvm_active_passive_enum is_active       = UVM_ACTIVE;
  bit                     back_to_back    = 1;               // 1: pipeline items, 0: one item at a time
  int unsigned            timeout_cycles  = TIMEOUT_CYCLES;  // HREADY low watchdog

  `uvm_object_utils_begin (ahb_cfg)
    `uvm_field_enum       (uvm_active_passive_enum ,is_active ,UVM_ALL_ON )
    `uvm_field_int        (back_to_back                       ,UVM_ALL_ON )
    `uvm_field_int        (timeout_cycles                     ,UVM_ALL_ON |UVM_DEC )
  `uvm_object_utils_end

  function new(string name="ahb_cfg");
    super.new(name);
  endfunction: new

endclass: ahb_cfg
