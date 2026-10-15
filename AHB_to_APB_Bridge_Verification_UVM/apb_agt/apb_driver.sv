/** Reactive APB slave (one instance per slave):
      SETUP  (PSEL=1, PENABLE=0) -> choose wait state / error
      ACCESS (PENABLE=1)         -> PREADY low for <wait> cycles, then PREADY high
    Write is committed to the slave memory at the end of ACCESS (strobe is applied) */
class apb_driver extends uvm_driver #(apb_transaction);
  `uvm_component_utils(apb_driver)

  local string msg = "[APB_VIP][APB_DRIVER]";

  virtual apb_if apb_vif;
  apb_cfg        cfg;

  /** Memory of this slave, key = word index */
  local data_t                  mem[int unsigned];

  /** Current transfer */
  local bit                     busy;
  local bit[SLAVE_ABITS-1:0]    cur_addr;
  local bit                     cur_write;
  local bit                     cur_err;
  local int unsigned            remaining;

  /** Value which is driven on the bus */
  local bit                     ready_v;
  local bit                     err_v;
  local data_t                  rdata_v;

  function new(string name="apb_driver", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    /** vif and cfg of this instance are set by apb_agent */
    if(!uvm_config_db#(virtual apb_if)::get(this,"","apb_vif",apb_vif))
      `uvm_fatal(get_type_name(),$sformatf("Failed to get from uvm_config_db. Please check!"))
    if(!uvm_config_db#(apb_cfg)::get(this,"","apb_cfg",cfg))
      `uvm_fatal(get_type_name(),$sformatf("Failed to get apb_cfg from uvm_config_db. Please check!"))
  endfunction: build_phase

  virtual task run_phase(uvm_phase phase);
    init_bus();
    forever begin
      @(apb_vif.drv_cb);
      if(apb_vif.drv_cb.PRESETn !== 1'b1) begin
        busy = 0;
        init_bus();
      end
      else drive_cycle();
    end
  endtask: run_phase

  local task drive_cycle();
    if(!busy) begin
      /** SETUP phase */
      if(apb_vif.drv_cb.PSEL === 1'b1 && apb_vif.drv_cb.PENABLE === 1'b0) start_transfer();
    end
    else if(apb_vif.drv_cb.PENABLE === 1'b1) begin
      /** ACCESS phase */
      if(ready_v) complete_transfer();
      else begin
        remaining--;
        if(remaining == 0) respond();
      end
    end
  endtask: drive_cycle

  local task start_transfer();
    cur_addr  = apb_vif.drv_cb.PADDR;
    cur_write = apb_vif.drv_cb.PWRITE;
    cur_err   = cfg.is_err_addr(cur_addr);
    remaining = $urandom_range(cfg.max_wait, cfg.min_wait);
    busy      = 1;
    if(remaining == 0) respond();
  endtask: start_transfer

  /** Drive PREADY (and read data / PSLVERR) */
  local task respond();
    ready_v = 1'b1;
    err_v   = cur_err;
    if(!cur_write) rdata_v = read_mem(cur_addr);
    drive_resp();
  endtask: respond

  /** PREADY is sampled high at this edge -> transfer is finished */
  local task complete_transfer();
    data_t cur_data;
    strb_t strb;
    if(cur_write && !cur_err) begin
      cur_data = read_mem(cur_addr);
      strb     = apb_vif.drv_cb.PSTRB;
      for(int byte_idx = 0; byte_idx < STRB_WIDTH; byte_idx++)
        if(strb[byte_idx]) cur_data[8*byte_idx +: 8] = apb_vif.drv_cb.PWDATA[8*byte_idx +: 8];
      mem[cur_addr[SLAVE_ABITS-1:2]] = cur_data;
    end
    busy    = 0;
    ready_v = 0;
    err_v   = 0;
    rdata_v = '0;
    drive_resp();
  endtask: complete_transfer

  local task init_bus();
    ready_v = 0;
    err_v   = 0;
    rdata_v = '0;
    drive_resp();
  endtask: init_bus

  local task drive_resp();
    apb_vif.drv_cb.PREADY  <= ready_v;
    apb_vif.drv_cb.PSLVERR <= err_v;
    apb_vif.drv_cb.PRDATA  <= rdata_v;
  endtask: drive_resp

  local function data_t read_mem(bit[SLAVE_ABITS-1:0] paddr);
    int unsigned widx = paddr[SLAVE_ABITS-1:2];
    if(mem.exists(widx)) return mem[widx];
    return cfg.get_init_data(paddr);
  endfunction: read_mem

  /** Backdoor access, for test use */
  function void poke(bit[SLAVE_ABITS-1:0] paddr, data_t data);
    mem[paddr[SLAVE_ABITS-1:2]] = data;
  endfunction: poke

  function data_t peek(bit[SLAVE_ABITS-1:0] paddr);
    return read_mem(paddr);
  endfunction: peek

endclass: apb_driver
