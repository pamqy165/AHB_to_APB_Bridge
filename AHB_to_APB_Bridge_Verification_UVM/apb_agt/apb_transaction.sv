class apb_transaction extends uvm_sequence_item;
  typedef enum bit {
       WRITE = 1
      ,READ  = 0
  } xact_type_enum;

  /** Collected by monitor: one transaction per completed APB transfer */
  int                      slave_idx;
  bit[SLAVE_ABITS-1:0]     addr;
  bit[2:0]                 pprot;
  xact_type_enum           xact_type;
  data_t                   wdata;
  strb_t                   pstrb;
  data_t                   rdata;
  bit                      slverr;
  int unsigned             wait_cycles;

  `uvm_object_utils_begin (apb_transaction)
    `uvm_field_int        (slave_idx                   ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (addr                        ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (pprot                       ,UVM_ALL_ON |UVM_BIN )
    `uvm_field_enum       (xact_type_enum ,xact_type   ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (wdata                       ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (pstrb                       ,UVM_ALL_ON |UVM_BIN )
    `uvm_field_int        (rdata                       ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (slverr                      ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (wait_cycles                 ,UVM_ALL_ON |UVM_DEC )
  `uvm_object_utils_end

  function new(string name="apb_transaction");
    super.new(name);
  endfunction: new

endclass: apb_transaction
