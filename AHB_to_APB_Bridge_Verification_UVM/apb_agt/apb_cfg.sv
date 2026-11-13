class apb_cfg extends uvm_object;

  localparam bit[7:0] INIT_PATTERN = 8'hA5;   // top byte
  localparam int      SLAVE_ID_LSB = 16;      // position of slave_idx

  // Structural settings
  uvm_active_passive_enum is_active   = UVM_ACTIVE;
  int                     slave_idx   = 0;
  bit                     err_addr_en = 0;
  bit[SLAVE_ABITS-1:0]    err_addr    = 0;
  bit[SLAVE_ABITS-1:0]    err_mask    = 12'hFFC;   // address bits compared with err_addr (default: the whole word, as before)
  int unsigned            wait_states = 0;

  `uvm_object_utils_begin (apb_cfg)
    `uvm_field_enum       (uvm_active_passive_enum ,is_active ,UVM_ALL_ON )
    `uvm_field_int        (slave_idx                          ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (err_addr_en                        ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (err_addr                           ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (err_mask                           ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (wait_states                        ,UVM_ALL_ON |UVM_DEC )
  `uvm_object_utils_end

  function new(string name="apb_cfg");
    super.new(name);
  endfunction: new

  function void check_cfg();
    if(slave_idx < 0 || slave_idx >= NUM_SLAVES)
      `uvm_fatal(get_type_name(),$sformatf("slave_idx = %0d is out of range [0:%0d]",slave_idx,NUM_SLAVES-1))
  endfunction: check_cfg

  function bit is_err_addr(bit[SLAVE_ABITS-1:0] paddr);
    return err_addr_en && ((paddr & err_mask) == (err_addr & err_mask));
  endfunction: is_err_addr

  //   [DATA_WIDTH-1:DATA_WIDTH-8] = INIT_PATTERN, [SLAVE_ID_LSB+:2] = slave_idx, [SLAVE_ABITS-3:0] = word index
  function data_t get_init_data(bit[SLAVE_ABITS-1:0] paddr);
    return (data_t'(INIT_PATTERN) << (DATA_WIDTH-8)) |
           (data_t'(slave_idx)    << SLAVE_ID_LSB)   |
            data_t'(paddr[SLAVE_ABITS-1:2]);
  endfunction: get_init_data

endclass: apb_cfg
