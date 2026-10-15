class ahb_monitor extends uvm_monitor;
  `uvm_component_utils(ahb_monitor)

  local string msg = "[AHB_VIP][AHB_MONITOR]";

  virtual ahb_if ahb_vif;

  /** One transaction (len = 1) is published for every beat, after its data phase is completed */
  uvm_analysis_port #(ahb_transaction) ap;

  local bit               data_vld;
  local addr_t            m_addr;
  local bit               m_write;
  local bit[2:0]          m_size;
  local bit[2:0]          m_burst;
  local bit[3:0]          m_prot;
  local bit               m_lock;
  local int unsigned      num_xact;

  function new(string name="ahb_monitor", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap = new("ap", this);
    if(!uvm_config_db#(virtual ahb_if)::get(null,"*","ahb_vif",ahb_vif))
      `uvm_fatal(get_type_name(),$sformatf("Failed to get from uvm_config_db. Please check!"))
  endfunction: build_phase

  virtual task run_phase(uvm_phase phase);
    forever begin
      @(ahb_vif.mon_cb);
      if(ahb_vif.mon_cb.HRESETn !== 1'b1) begin
        data_vld = 0;
        continue;
      end
      /** Pipeline only advance when HREADY = 1 */
      if(ahb_vif.mon_cb.HREADY === 1'b1) begin
        if(data_vld) begin 
          m_wait = wait_cnt; 
          publish_beat(); 
        end
        wait_cnt = 0;
        capture_addr_phase();
      end
      else if(data_vld) wait_cnt++;
    end
  endtask: run_phase

  /** Address phase sampled when HREADY = 1, it is the data phase of the next cycle */
  local task capture_addr_phase();
    data_vld = ahb_vif.mon_cb.HSEL === 1'b1 &&
               (ahb_vif.mon_cb.HTRANS === HTRANS_NONSEQ || ahb_vif.mon_cb.HTRANS === HTRANS_SEQ);
    if(data_vld) begin
      m_addr   = ahb_vif.mon_cb.HADDR;
      m_write  = ahb_vif.mon_cb.HWRITE;
      m_size   = ahb_vif.mon_cb.HSIZE;
      m_burst  = ahb_vif.mon_cb.HBURST;
      m_prot   = ahb_vif.mon_cb.HPROT;
      m_lock   = ahb_vif.mon_cb.HMASTLOCK;
    end
  endtask: capture_addr_phase

  local task publish_beat();
    ahb_transaction xact = ahb_transaction::type_id::create("xact");
    xact.addr       = m_addr;
    xact.xact_type  = m_write ? ahb_transaction::WRITE : ahb_transaction::READ;
    xact.xfer_size  = hsize_e'(m_size);
    xact.burst_type = hburst_e'(m_burst);
    xact.prot       = m_prot;
    xact.lock       = m_lock;
    xact.len        = 1;
    xact.wdata      = new[1];
    xact.rdata      = new[1];
    xact.resp       = new[1];
    if(m_write) xact.wdata[0] = ahb_vif.mon_cb.HWDATA;
    else        xact.rdata[0] = ahb_vif.mon_cb.HRDATA;
    xact.resp[0] = ahb_vif.mon_cb.HRESP;
    num_xact++;
    `uvm_info(msg,$sformatf("Collected beat:\n%s",xact.sprint()),UVM_HIGH)
    ap.write(xact);
  endtask: publish_beat

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info(msg,$sformatf("Total %0d beats collected",num_xact),UVM_LOW)
  endfunction: report_phase

endclass: ahb_monitor
