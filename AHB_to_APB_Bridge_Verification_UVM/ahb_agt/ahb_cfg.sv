class ahb_cfg extends uvm_object;

  uvm_active_passive_enum is_active = UVM_ACTIVE;

  `uvm_object_utils_begin (ahb_cfg)
    `uvm_field_enum       (uvm_active_passive_enum ,is_active ,UVM_ALL_ON )
  `uvm_object_utils_end

  function new(string name="ahb_cfg");
    super.new(name);
  endfunction: new

endclass: ahb_cfg
