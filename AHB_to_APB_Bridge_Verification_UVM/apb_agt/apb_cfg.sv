class apb_cfg extends uvm_object;

  uvm_active_passive_enum is_active    = UVM_ACTIVE;
  int                     slave_idx    = 0;           // which slave of the bridge (0..NUM_SLAVES-1)

  /** Slave response behavior */
  int unsigned            min_wait     = 0;           // wait state (PREADY low cycles)
  int unsigned            max_wait     = 3;
  bit                     force_err    = 0;           // 1: PSLVERR on every transfer
  bit                     err_addr_en  = 1;           // 1: PSLVERR on err_addr
  bit[SLAVE_ABITS-1:0]    err_addr     = 12'hFFC;

  `uvm_object_utils_begin (apb_cfg)
    `uvm_field_enum       (uvm_active_passive_enum ,is_active ,UVM_ALL_ON )
    `uvm_field_int        (slave_idx                          ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (min_wait                           ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (max_wait                           ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (force_err                          ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (err_addr_en                        ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (err_addr                           ,UVM_ALL_ON |UVM_HEX )
  `uvm_object_utils_end

  function new(string name="apb_cfg");
    super.new(name);
  endfunction: new

  /** Shared by driver and scoreboard so that both use the same rule */
  function bit is_err_addr(bit[SLAVE_ABITS-1:0] paddr);
    return force_err ||
           (err_addr_en && (paddr[SLAVE_ABITS-1:2] == err_addr[SLAVE_ABITS-1:2]));
  endfunction: is_err_addr

  /** Initial content of every slave register (same as apb_slave_model) */
  function data_t get_init_data(bit[SLAVE_ABITS-1:0] paddr);
    return 32'hA500_0000 | data_t'(paddr[SLAVE_ABITS-1:2]);
  endfunction: get_init_data

endclass: apb_cfg
