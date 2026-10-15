class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)

  local string msg = "[APB_VIP][APB_MONITOR]";

  virtual apb_if apb_vif;
  apb_cfg        cfg;

  /** One transaction is published for every completed APB transfer of this slave */
  uvm_analysis_port #(apb_transaction) ap;

  local int unsigned  wait_cnt;
  local int unsigned  num_xact;

  function new(string name="apb_monitor", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap = new("ap", this);
    /** vif and cfg of this instance are set by apb_agent */
    if(!uvm_config_db#(virtual apb_if)::get(this,"","apb_vif",apb_vif))
      `uvm_fatal(get_type_name(),$sformatf("Failed to get from uvm_config_db. Please check!"))
    if(!uvm_config_db#(apb_cfg)::get(this,"","apb_cfg",cfg))
      `uvm_fatal(get_type_name(),$sformatf("Failed to get apb_cfg from uvm_config_db. Please check!"))
  endfunction: build_phase

  virtual task run_phase(uvm_phase phase);
    forever begin
      @(apb_vif.mon_cb);
      if(apb_vif.mon_cb.PRESETn !== 1'b1 ||
         apb_vif.mon_cb.PSEL    !== 1'b1 ||
         apb_vif.mon_cb.PENABLE !== 1'b1) begin
        wait_cnt = 0;
        continue;
      end
      /** ACCESS phase: transfer is finished when PREADY = 1 */
      if(apb_vif.mon_cb.PREADY === 1'b1) begin
        publish_transfer();
        wait_cnt = 0;
      end
      else wait_cnt++;
    end
  endtask: run_phase

  local task publish_transfer();
    apb_transaction xact = apb_transaction::type_id::create("xact");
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
    `uvm_info(msg,$sformatf("Collected transfer:\n%s",xact.sprint()),UVM_HIGH)
    ap.write(xact);
  endtask: publish_transfer

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info(msg,$sformatf("Slave %0d: total %0d transfers collected",cfg.slave_idx,num_xact),UVM_LOW)
  endfunction: report_phase

endclass: apb_monitor
