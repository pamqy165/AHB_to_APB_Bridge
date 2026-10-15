class ahb_driver extends uvm_driver #(ahb_transaction);
  `uvm_component_utils(ahb_driver)

  local string msg = "[AHB_VIP][AHB_DRIVER]";

  virtual ahb_if ahb_vif;
  ahb_cfg        cfg;

  /** Pipeline state: address phase of beat N overlaps data phase of beat N-1 */
  local ahb_transaction pending_xact;   // fetched, still waiting its IDLE cycles
  local ahb_transaction addr_xact;      // transaction in address phase
  local ahb_transaction data_xact;      // transaction in data phase
  local int unsigned    addr_beat;
  local int unsigned    data_beat;
  local int unsigned    idle_cnt;
  local int unsigned    wait_cnt;
  local bit             item_open;      // item got from sequencer but not item_done yet
  local int unsigned    obj_cnt;        // number of raised objection
  local uvm_phase       run_ph;

  function new(string name="ahb_driver", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    /** Applying the virtual interface received through the config db */
    if(!uvm_config_db#(virtual ahb_if)::get(null,"*","ahb_vif",ahb_vif))
      `uvm_fatal(get_type_name(),$sformatf("Failed to get from uvm_config_db. Please check!"))
    if(!uvm_config_db#(ahb_cfg)::get(this,"","ahb_cfg",cfg)) begin
      `uvm_info(msg,$sformatf("No ahb_cfg found, use default"),UVM_LOW)
      cfg = ahb_cfg::type_id::create("cfg");
    end
  endfunction: build_phase

  virtual task run_phase(uvm_phase phase);
    run_ph = phase;
    phase.phase_done.set_drain_time(this, 30ns);   // let monitor/scoreboard finish the last beat
    init_bus();
    forever begin
      @(ahb_vif.drv_cb);
      if(ahb_vif.drv_cb.HRESETn !== 1'b1) begin
        flush();
        init_bus();
      end
      else drive_cycle();
    end
  endtask: run_phase

  /** One clock cycle of the AHB-Lite pipeline, only advance when HREADY = 1 */
  local task drive_cycle();
    if(ahb_vif.drv_cb.HREADY !== 1'b1) begin
      wait_cnt++;
      if(wait_cnt == cfg.timeout_cycles)
        `uvm_error(msg,$sformatf("HREADY is low for %0d cycles. Please check!",cfg.timeout_cycles))
      return;
    end
    wait_cnt = 0;

    /** 1. Data phase of data_xact is completed */
    if(data_xact != null) begin
      data_xact.rdata[data_beat] = ahb_vif.drv_cb.HRDATA;
      data_xact.resp[data_beat]  = ahb_vif.drv_cb.HRESP;
      if(data_beat == data_xact.len - 1) finish_xact(data_xact);
    end

    /** 2. Address phase -> data phase */
    data_xact = addr_xact;
    data_beat = addr_beat;

    /** 3. Next address phase */
    next_addr();

    /** 4. Write data of the beat which is in data phase */
    if(data_xact != null && data_xact.xact_type == ahb_transaction::WRITE)
      ahb_vif.drv_cb.HWDATA <= data_xact.wdata[data_beat];
  endtask: drive_cycle

  /** Choose what is driven in the next address phase: SEQ beat, new NONSEQ or IDLE */
  local task next_addr();
    if(addr_xact != null && (addr_beat + 1) < addr_xact.len) begin
      addr_beat++;
      drive_addr(addr_xact, addr_beat);
      return;
    end
    addr_xact = null;

    /** back_to_back = 0: wait the previous transaction done before getting a new one */
    if(pending_xact == null && (cfg.back_to_back || data_xact == null)) fetch_xact();

    if(pending_xact != null) begin
      if(idle_cnt > 0) begin
        idle_cnt--;
        drive_idle();
      end
      else begin
        addr_xact    = pending_xact;
        pending_xact = null;
        addr_beat    = 0;
        drive_addr(addr_xact, 0);
      end
    end
    else drive_idle();
  endtask: next_addr

  local task fetch_xact();
    ahb_transaction xact;
    seq_item_port.try_next_item(xact);
    if(xact == null) return;
    item_open = 1;
    run_ph.raise_objection(this, "AHB transaction is on going");
    obj_cnt++;
    xact.init_result();
    pending_xact = xact;
    idle_cnt     = xact.idle_cycles;
    `uvm_info(msg,$sformatf("Get transaction:\n%s",xact.sprint()),UVM_HIGH)
    if(cfg.back_to_back) release_item();
  endtask: fetch_xact

  local function void finish_xact(ahb_transaction xact);
    `uvm_info(msg,$sformatf("Done transaction:\n%s",xact.sprint()),UVM_HIGH)
    if(!cfg.back_to_back) release_item();
    if(obj_cnt > 0) begin
      run_ph.drop_objection(this, "AHB transaction is done");
      obj_cnt--;
    end
  endfunction: finish_xact

  local function void release_item();
    if(item_open) begin
      seq_item_port.item_done();
      item_open = 0;
    end
  endfunction: release_item

  /** Reset in the middle of simulation: drop everything */
  local task flush();
    addr_xact    = null;
    data_xact    = null;
    pending_xact = null;
    wait_cnt     = 0;
    release_item();
    while(obj_cnt > 0) begin
      run_ph.drop_objection(this, "AHB reset");
      obj_cnt--;
    end
  endtask: flush

  local task init_bus();
    ahb_vif.drv_cb.HSEL      <= 1'b1;
    ahb_vif.drv_cb.HTRANS    <= HTRANS_IDLE;
    ahb_vif.drv_cb.HADDR     <= '0;
    ahb_vif.drv_cb.HWRITE    <= 1'b0;
    ahb_vif.drv_cb.HSIZE     <= HSIZE_WORD;
    ahb_vif.drv_cb.HBURST    <= HBURST_SINGLE;
    ahb_vif.drv_cb.HPROT     <= 4'b0011;
    ahb_vif.drv_cb.HMASTLOCK <= 1'b0;
    ahb_vif.drv_cb.HWDATA    <= '0;
  endtask: init_bus

  local task drive_idle();
    ahb_vif.drv_cb.HTRANS    <= HTRANS_IDLE;
  endtask: drive_idle

  local task drive_addr(ahb_transaction xact, int unsigned beat);
    ahb_vif.drv_cb.HSEL      <= 1'b1;
    ahb_vif.drv_cb.HTRANS    <= xact.get_beat_trans(beat);
    ahb_vif.drv_cb.HADDR     <= xact.get_beat_addr(beat);
    ahb_vif.drv_cb.HWRITE    <= (xact.xact_type == ahb_transaction::WRITE);
    ahb_vif.drv_cb.HSIZE     <= xact.xfer_size;
    ahb_vif.drv_cb.HBURST    <= xact.burst_type;
    ahb_vif.drv_cb.HPROT     <= xact.prot;
    ahb_vif.drv_cb.HMASTLOCK <= xact.lock;
  endtask: drive_addr

endclass: ahb_driver
