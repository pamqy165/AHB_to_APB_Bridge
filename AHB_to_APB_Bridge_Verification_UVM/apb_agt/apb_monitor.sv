class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)

  virtual apb_if.MON apb_vif;
  apb_cfg            cfg;

  uvm_analysis_port #(apb_transaction) item_observed_port;

  local int unsigned  wait_cnt;
  local int unsigned  num_xact;

  function new(string name="apb_monitor", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  // Build phase
  virtual function void build_phase(uvm_phase phase);
    virtual apb_if full_vif;
    super.build_phase(phase);
    item_observed_port = new("item_observed_port", this);

    if(!uvm_config_db#(virtual apb_if)::get(this,"","apb_vif",full_vif))
      `uvm_fatal(get_type_name(), "Cannot get virtual interface 'apb_vif' from uvm_config_db")
    apb_vif = full_vif;  

    if(!uvm_config_db#(apb_cfg)::get(this,"","apb_cfg",cfg))
      `uvm_fatal(get_type_name(), "Cannot get 'apb_cfg' from uvm_config_db")
  endfunction: build_phase

  // Run phase
  virtual task run_phase(uvm_phase phase);
    forever begin
      @(apb_vif.mon_cb);
      if(apb_vif.mon_cb.PRESETn !== 1'b1 ||
         apb_vif.mon_cb.PSEL    !== 1'b1 ||
         apb_vif.mon_cb.PENABLE !== 1'b1) begin
        wait_cnt = 0;
        continue;
      end

      // ACCESS phase: transfer is finished when PREADY = 1
      if(apb_vif.mon_cb.PREADY === 1'b1) begin
        publish_transfer();
        wait_cnt = 0;
      end
      else wait_cnt++;
    end
  endtask: run_phase

  // Publish a transfer to the analysis port, after checking for X/Z on sampled signals
  local function void publish_transfer();
    apb_transaction xact = apb_transaction::type_id::create("xact");

    // X/Z check: sampled values are copied into 2-state fields, an X would be hidden as 0
    if($isunknown({apb_vif.mon_cb.PADDR, 
                   apb_vif.mon_cb.PPROT, 
                   apb_vif.mon_cb.PWRITE,
                   apb_vif.mon_cb.PSTRB, 
                   apb_vif.mon_cb.PSLVERR}))
      `uvm_error(get_type_name(), $sformatf("Slave %0d: X/Z on PADDR/PPROT/PWRITE/PSTRB/PSLVERR", cfg.slave_idx))

    // Write: only the bytes enabled by PSTRB must be valid
    if(apb_vif.mon_cb.PWRITE === 1'b1 &&
       $isunknown(apb_vif.mon_cb.PWDATA & strb_to_mask(apb_vif.mon_cb.PSTRB)))
      `uvm_error(get_type_name(), $sformatf("Slave %0d: X/Z on PWDATA (enabled byte lanes)", cfg.slave_idx))
      
    // Read: data is meaningful only when there is no error
    if(apb_vif.mon_cb.PWRITE === 1'b0 && 
       apb_vif.mon_cb.PSLVERR === 1'b0 &&
       $isunknown(apb_vif.mon_cb.PRDATA))
      `uvm_error(get_type_name(), $sformatf("Slave %0d: X/Z on PRDATA", cfg.slave_idx))

    xact.slave_idx   = cfg.slave_idx;
    xact.addr        = apb_vif.mon_cb.PADDR;
    xact.pprot       = apb_vif.mon_cb.PPROT;
    xact.xact_type   = apb_vif.mon_cb.PWRITE ? apb_transaction::WRITE : apb_transaction::READ;
    xact.pstrb       = apb_vif.mon_cb.PSTRB;
    xact.slverr      = apb_vif.mon_cb.PSLVERR;
    xact.wait_cycles = wait_cnt;

    if(apb_vif.mon_cb.PWRITE) xact.wdata = apb_vif.mon_cb.PWDATA;
    else                      xact.rdata = apb_vif.mon_cb.PRDATA;
    num_xact++;
    `uvm_info(get_type_name(), $sformatf("Collected transfer:\n%s", xact.sprint()), UVM_HIGH)
    item_observed_port.write(xact);
  endfunction: publish_transfer

  // Report phase: print the number of transfers collected
  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info(get_type_name(), $sformatf("Slave %0d: total %0d transfers collected", cfg.slave_idx, num_xact), UVM_LOW)
  endfunction: report_phase

endclass: apb_monitor
