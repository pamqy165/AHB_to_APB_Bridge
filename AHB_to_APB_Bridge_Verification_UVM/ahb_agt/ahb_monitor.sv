class ahb_monitor extends uvm_monitor;
  `uvm_component_utils(ahb_monitor)

  virtual ahb_if.MON ahb_vif;
  uvm_analysis_port #(ahb_transaction) item_observed_port;

  // Beat which is in data phase: its address phase was captured, its data phase is not finished yet
  local bit               data_phase_valid;   // 1 = the beat in data phase is valid, 0 = no beat in data phase
  local addr_t            m_addr;             // HADDR of that beat
  local bit               m_write;            // HWRITE
  local bit[2:0]          m_size;             // HSIZE
  local bit[2:0]          m_burst;            // HBURST
  local bit[3:0]          m_prot;             // HPROT
  local bit               m_lock;             // HMASTLOCK
  local htrans_e          m_trans;            // HTRANS: NONSEQ (first beat) or SEQ
  local int unsigned      m_beat_idx;         // 0 = first beat of a burst

  function new(string name="ahb_monitor", uvm_component parent);
    super.new(name,parent);
    item_observed_port = new("item_observed_port", this);
  endfunction: new

  // Build phase: Get the virtual interface from uvm_config_db
  virtual function void build_phase(uvm_phase phase);
    virtual ahb_if full_vif;
    super.build_phase(phase);
    if(!uvm_config_db#(virtual ahb_if)::get(this,"","ahb_vif",full_vif))
      `uvm_fatal(get_type_name(),"Cannot get virtual interface 'ahb_vif' from uvm_config_db")
    ahb_vif = full_vif; 
  endfunction: build_phase

  // Run phase: Monitor the bus and collect transactions
  virtual task run_phase(uvm_phase phase);
    forever begin
      @(ahb_vif.mon_cb);
      
      if(ahb_vif.mon_cb.HRESETn !== 1'b1) begin
        data_phase_valid  = 0;
        m_beat_idx        = 0;
        continue;
      end

      if(ahb_vif.mon_cb.HREADY === 1'b1) begin
        if(data_phase_valid) publish_beat(); 
        capture_addr_phase();    
      end
    end
  endtask: run_phase

  // The address phase of a beat is finished, capture and update the beat index
  local function void capture_addr_phase();
    data_phase_valid = ahb_vif.mon_cb.HSEL === 1'b1 &&
                      (ahb_vif.mon_cb.HTRANS === HTRANS_NONSEQ || 
                       ahb_vif.mon_cb.HTRANS === HTRANS_SEQ);
    if(!data_phase_valid) return;

    m_addr     = ahb_vif.mon_cb.HADDR;
    m_write    = ahb_vif.mon_cb.HWRITE;
    m_size     = ahb_vif.mon_cb.HSIZE;
    m_burst    = ahb_vif.mon_cb.HBURST;
    m_prot     = ahb_vif.mon_cb.HPROT;
    m_lock     = ahb_vif.mon_cb.HMASTLOCK;
    m_trans    = htrans_e'(ahb_vif.mon_cb.HTRANS);
    m_beat_idx = (m_trans == HTRANS_NONSEQ) ? 0 : m_beat_idx + 1;
  endfunction: capture_addr_phase

  // The data phase of a beat is finished, publish the beat to the analysis port
  local function void publish_beat();
    ahb_transaction xact = ahb_transaction::type_id::create("xact");
    if($isunknown(ahb_vif.mon_cb.HRESP))
      `uvm_error(get_type_name(),$sformatf("HRESP is X/Z at the end of data phase (addr 0x%0h)",m_addr))

    xact.addr       = m_addr;
    xact.xact_type  = m_write ? ahb_transaction::WRITE : ahb_transaction::READ;
    xact.xfer_size  = hsize_e'(m_size);
    xact.burst_type = hburst_e'(m_burst);
    xact.prot       = m_prot;
    xact.lock       = m_lock;
    xact.htrans     = m_trans;
    xact.beat_index = m_beat_idx;
    xact.unmapped   = !is_mapped(m_addr);
    xact.num_beats  = 1;
    xact.wdata      = new[1];
    xact.rdata      = new[1];
    xact.resp       = new[1];
    if(m_write) xact.wdata[0] = ahb_vif.mon_cb.HWDATA;
    else        xact.rdata[0] = ahb_vif.mon_cb.HRDATA;
    xact.resp[0] = hresp_e'(ahb_vif.mon_cb.HRESP);

    `uvm_info(get_type_name(),$sformatf("Collected beat: %s %s %s %s, addr=0x%08h, beat_index=%0d, resp=%s",
      xact.xact_type.name(),xact.burst_type.name(),xact.xfer_size.name(),xact.htrans.name(),
      xact.addr,xact.beat_index,xact.resp[0].name()),UVM_MEDIUM)
    `uvm_info(get_type_name(),$sformatf("Collected beat:\n%s",xact.sprint()),UVM_HIGH)
    
    item_observed_port.write(xact);
  endfunction: publish_beat
  
endclass: ahb_monitor
