class env_cfg extends uvm_object;

  ahb_cfg ahb_cfg_h;
  apb_cfg apb_cfg_h[NUM_SLAVES];

  bit     has_scoreboard = 1;
  bit     has_coverage   = 1;

  `uvm_object_utils_begin (env_cfg)
    `uvm_field_object       (ahb_cfg_h                  ,UVM_DEFAULT )
    `uvm_field_sarray_object(apb_cfg_h                  ,UVM_DEFAULT )
    `uvm_field_int          (has_scoreboard             ,UVM_DEFAULT |UVM_DEC )
    `uvm_field_int          (has_coverage               ,UVM_DEFAULT |UVM_DEC )
  `uvm_object_utils_end

  function new(string name = "env_cfg");
    super.new(name);
    ahb_cfg_h = ahb_cfg::type_id::create("ahb_cfg_h");
    foreach(apb_cfg_h[idx]) begin
      apb_cfg_h[idx] = apb_cfg::type_id::create($sformatf("apb_cfg_h_%0d", idx));
      apb_cfg_h[idx].slave_idx = idx;   
    end
  endfunction: new

  // Check the configuration for consistency
  function void check_cfg();
    foreach(apb_cfg_h[idx]) begin
      if(apb_cfg_h[idx].slave_idx != idx)
        `uvm_fatal(get_type_name(),$sformatf("apb_cfg_h[%0d].slave_idx = %0d, it must be %0d",
          idx, apb_cfg_h[idx].slave_idx, idx))
      if(apb_cfg_h[idx].wait_states + 10 > TIMEOUT_CYCLES)
        `uvm_fatal(get_type_name(),$sformatf("apb_cfg_h[%0d].wait_states = %0d is too large (limit %0d, TIMEOUT_CYCLES = %0d)",
          idx, apb_cfg_h[idx].wait_states, TIMEOUT_CYCLES-10, TIMEOUT_CYCLES))
    end
  endfunction: check_cfg

endclass: env_cfg
