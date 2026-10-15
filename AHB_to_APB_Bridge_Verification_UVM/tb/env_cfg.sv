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

  function new(string name="env_cfg");
    super.new(name);
    ahb_cfg_h = ahb_cfg::type_id::create("ahb_cfg_h");
    foreach(apb_cfg_h[idx]) begin
      apb_cfg_h[idx] = apb_cfg::type_id::create($sformatf("apb_cfg_h_%0d",idx));
      apb_cfg_h[idx].slave_idx = idx;
    end
    /** Same as the old apb_slave_model: slave2 error at 0x010, the others at 0xFFC */
    apb_cfg_h[2].err_addr = 12'h010;
  endfunction: new

endclass: env_cfg
