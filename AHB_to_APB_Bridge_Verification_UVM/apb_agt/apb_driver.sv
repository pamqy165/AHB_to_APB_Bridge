class apb_driver extends uvm_driver #(apb_transaction);
  `uvm_component_utils(apb_driver)

  virtual apb_if.DRV apb_vif;
  apb_cfg            cfg;

  // Memory of this slave, key = word index
  local data_t       mem[int unsigned];

  function new(string name="apb_driver", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  // Build phase
  virtual function void build_phase(uvm_phase phase);
    virtual apb_if full_vif;
    super.build_phase(phase);

    if(!uvm_config_db#(virtual apb_if)::get(this,"","apb_vif",full_vif))
      `uvm_fatal(get_type_name(),"Cannot get virtual interface 'apb_vif' from uvm_config_db")
    apb_vif = full_vif; 

    if(!uvm_config_db#(apb_cfg)::get(this,"","apb_cfg",cfg))
      `uvm_fatal(get_type_name(),"Cannot get 'apb_cfg' from uvm_config_db")
  endfunction: build_phase

  // Run phase
  virtual task run_phase(uvm_phase phase);
    drive_response(1'b0, 1'b0, '0);
    forever serve_transfer();
  endtask: run_phase

  // Serve a transfer: wait for the SETUP phase, then wait for the configured number of wait states, then drive the response
  local task serve_transfer();
    bit[SLAVE_ABITS-1:0] addr;
    bit                  is_write;
    bit                  is_error;
    int unsigned         wait_states;

    // SETUP phase: PSEL = 1 and PENABLE = 0
    do begin
      @(apb_vif.drv_cb);
      if(in_reset()) return;
    end 
    while(!(apb_vif.drv_cb.PSEL === 1'b1 && apb_vif.drv_cb.PENABLE === 1'b0));

    addr        = apb_vif.drv_cb.PADDR;
    is_write    = apb_vif.drv_cb.PWRITE;
    is_error    = cfg.is_err_addr(addr);
    wait_states = cfg.wait_states;
  
    `uvm_info(get_type_name(),$sformatf("Slave %0d: %s addr = 0x%03h, %0d wait state(s), error = %0d",
      cfg.slave_idx, is_write ? "WRITE" : "READ", addr, wait_states, is_error), UVM_HIGH)

    // Wait states
    repeat(wait_states) begin
      @(apb_vif.drv_cb);
      if(in_reset()) return;
    end

    // Drive the response: PREADY = 1, PSLVERR = is_error, PRDATA = read_mem() for a read
    drive_response(1'b1, is_error, is_write ? '0 : read_mem(addr));

    // Wait for the caller to drop PSEL, then update the memory for a write
    @(apb_vif.drv_cb);
    if(in_reset()) return;
    if(is_write && !is_error)   
      write_mem(addr, apb_vif.drv_cb.PWDATA, apb_vif.drv_cb.PSTRB);
    drive_response(1'b0, 1'b0, '0);  
  endtask: serve_transfer

  // Reset active: release the response pins and tell the caller to drop the transfer
  local function bit in_reset();
    if(apb_vif.drv_cb.PRESETn === 1'b1) return 1'b0;
    drive_response(1'b0, 1'b0, '0);
    return 1'b1;
  endfunction: in_reset

  // Drive the response pins: PREADY, PSLVERR, PRDATA
  local function void drive_response(bit ready, bit err, data_t rdata);
    apb_vif.drv_cb.PREADY  <= ready;
    apb_vif.drv_cb.PSLVERR <= err;
    apb_vif.drv_cb.PRDATA  <= rdata;
  endfunction: drive_response

  // Read a word of the memory
  local function data_t read_mem(bit[SLAVE_ABITS-1:0] paddr);
    int unsigned widx = paddr[SLAVE_ABITS-1:2];
    if(mem.exists(widx)) return mem[widx];
    return cfg.get_init_data(paddr);
  endfunction: read_mem

  // Write a word of the memory
  local function void write_mem(bit[SLAVE_ABITS-1:0] paddr, data_t data, strb_t strb);
    data_t word = read_mem(paddr);
    for(int byte_idx = 0; byte_idx < STRB_WIDTH; byte_idx++)
      if(strb[byte_idx]) word[8*byte_idx +: 8] = data[8*byte_idx +: 8];
    mem[paddr[SLAVE_ABITS-1:2]] = word;
  endfunction: write_mem

  // Backdoor access to the memory, for test use (load data before a test).
  // The scoreboard keeps its own reference memory: it must be updated with the same data.
  function void poke(bit[SLAVE_ABITS-1:0] paddr, data_t data);
    mem[paddr[SLAVE_ABITS-1:2]] = data;
  endfunction: poke

  function data_t peek(bit[SLAVE_ABITS-1:0] paddr);
    return read_mem(paddr);
  endfunction: peek

endclass: apb_driver
