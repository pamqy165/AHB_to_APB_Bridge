class ahb_driver extends uvm_driver #(ahb_transaction);
  `uvm_component_utils(ahb_driver)

  virtual ahb_if.DRV ahb_vif;

  // Pipeline state: address phase of beat N overlaps data phase of beat N-1
  local ahb_transaction addr_xact;      // transaction in address phase
  local ahb_transaction data_xact;      // transaction in data phase
  local int unsigned    addr_beat;      // beat of addr_xact which is in address phase
  local int unsigned    data_beat;      // beat of data_xact which is in data phase
  local int unsigned    wait_cnt;       // cycles HREADY has been low

  function new(string name="ahb_driver", uvm_component parent);
    super.new(name, parent);
  endfunction: new

  // Build phase: get the virtual interface from uvm_config_db
  virtual function void build_phase(uvm_phase phase);
    virtual ahb_if full_vif;
    super.build_phase(phase);
    if(!uvm_config_db#(virtual ahb_if)::get(this,"","ahb_vif",full_vif))
      `uvm_fatal(get_type_name(),"Cannot get virtual interface 'ahb_vif' from uvm_config_db")
    ahb_vif = full_vif;
  endfunction: build_phase

  // Run phase: drive the AHB-Lite bus, one clock cycle at a time
  virtual task run_phase(uvm_phase phase);
    drive_reset_values();                   
    wait(ahb_vif.HRESETn === 1'b1);      
    forever begin
      @(ahb_vif.drv_cb);
      if(ahb_vif.drv_cb.HRESETn !== 1'b1) begin
        flush_pipeline();                   
        drive_reset_values();
      end
      else drive_pipeline();
    end
  endtask: run_phase

  // Drive the AHB-Lite bus for one clock cycle, including the pipeline of address and data phases
  local task drive_pipeline();
    // 0. AHB-Lite: the bus only moves forward when HREADY = 1
    if(ahb_vif.drv_cb.HREADY !== 1'b1) begin
      wait_cnt++;
      if(wait_cnt == TIMEOUT_CYCLES)
        `uvm_error(get_type_name(),$sformatf("HREADY is low for %0d cycles. Please check!",TIMEOUT_CYCLES))
      return;
    end
    wait_cnt = 0;
    // 1. The beat in data phase is finished
    complete_data_phase();

    // 2. The beat in address phase moves to data phase
    data_xact = addr_xact;
    data_beat = addr_beat;

    // 3. A new beat or IDLE takes the address phase
    drive_next_addr_phase();

    // 4. Write data of the beat which is now in data phase
    drive_write_data();
  endtask: drive_pipeline

  // Complete the data phase of the transaction in data_xact, and return it to the sequence if it is the last beat
  local function void complete_data_phase();
    if(data_xact == null) return;

    // An invalid cycle has no data phase: nothing to sample, it is only returned to the sequence
    if(data_xact.cycle_type == ahb_transaction::CYCLE_VALID) begin
      if($isunknown(ahb_vif.drv_cb.HRESP))
        `uvm_error(get_type_name(),$sformatf("HRESP is X/Z at the end of data phase (beat %0d)",data_beat))
      data_xact.rdata[data_beat] = ahb_vif.drv_cb.HRDATA;
      data_xact.resp[data_beat]  = hresp_e'(ahb_vif.drv_cb.HRESP);
    end

    if(data_beat == data_xact.num_beats - 1) begin
      `uvm_info(get_type_name(),$sformatf("Done transaction:\n%s", data_xact.sprint()), UVM_HIGH)
      seq_item_port.put_response(data_xact);
    end
  endfunction: complete_data_phase

  // Drive the address phase of the next beat: the next beat of the transaction in address phase,
  // the first beat of a new transaction, or IDLE if there is nothing to send
  local task drive_next_addr_phase();
    // If the transaction in address phase still has beats, drive the next one
    if((addr_xact != null) && ((addr_beat + 1) < addr_xact.num_beats)) begin
      addr_beat++;
      drive_addr_phase(addr_xact, addr_beat);
      return;                              
    end
    addr_xact = null;

    // The address phase is free: take a new transaction from the sequencer if there is one
    fetch_item_from_sequencer();          
    if(addr_xact != null) begin
      addr_beat = 0;
      drive_addr_phase(addr_xact, 0);
    end
    else begin
      ahb_vif.drv_cb.HSEL   <= 1'b1;     // an invalid cycle may have set HSEL = 0
      ahb_vif.drv_cb.HTRANS <= HTRANS_IDLE;
    end
  endtask: drive_next_addr_phase


  // Drive the write data of the beat which is now in data phase, if it is a write transaction
  local function void drive_write_data();
    if((data_xact != null) && (data_xact.cycle_type == ahb_transaction::CYCLE_VALID) &&
       (data_xact.xact_type == ahb_transaction::WRITE))
      ahb_vif.drv_cb.HWDATA <= data_xact.wdata[data_beat];
  endfunction: drive_write_data

  // Get a new transaction from the sequencer, clone it, and put the clone in the address phase (addr_xact).
  local task fetch_item_from_sequencer();
    ahb_transaction req_item;   
    ahb_transaction xact;     
    seq_item_port.try_next_item(req_item);
    if(req_item == null) return;
    $cast(xact, req_item.clone());
    xact.set_id_info(req_item);    
    seq_item_port.item_done(); 
    xact.init_result();
    addr_xact = xact;
    `uvm_info(get_type_name(),$sformatf("Get transaction:\n%s", xact.sprint()), UVM_HIGH)
  endtask: fetch_item_from_sequencer
  
  // Drive the address-phase signals of one beat of a transaction
  local function void drive_addr_phase(ahb_transaction xact, int unsigned beat);
    ahb_vif.drv_cb.HSEL      <= (xact.cycle_type != ahb_transaction::CYCLE_HSEL_LOW);
    ahb_vif.drv_cb.HTRANS    <= xact.get_beat_trans(beat);
    ahb_vif.drv_cb.HADDR     <= xact.get_beat_addr(beat);
    ahb_vif.drv_cb.HWRITE    <= (xact.xact_type == ahb_transaction::WRITE);
    ahb_vif.drv_cb.HSIZE     <= xact.xfer_size;
    ahb_vif.drv_cb.HBURST    <= xact.burst_type;
    ahb_vif.drv_cb.HPROT     <= xact.prot;
    ahb_vif.drv_cb.HMASTLOCK <= xact.lock;
  endfunction: drive_addr_phase

  // Reset in the middle of the test: drop everything, but still answer the sequences so they do not hang
  local function void flush_pipeline();
    ahb_transaction aborted_items[$];
    // addr_xact and data_xact can be the same object (multi-beat burst)
    if(data_xact != null)                           aborted_items.push_back(data_xact);
    if(addr_xact != null && addr_xact != data_xact) aborted_items.push_back(addr_xact);
    foreach(aborted_items[i]) begin
      `uvm_warning(get_type_name(),$sformatf("Transaction (addr=0x%0h) is aborted by reset", aborted_items[i].addr))
      seq_item_port.put_response(aborted_items[i]);
    end
    addr_xact    = null;
    data_xact    = null;
    addr_beat    = 0;
    data_beat    = 0;
    wait_cnt     = 0;
  endfunction: flush_pipeline

  // Value of the bus at start and during reset, so that the slave sees a valid (idle) bus
  local function void drive_reset_values();
    ahb_vif.drv_cb.HSEL      <= 1'b1;
    ahb_vif.drv_cb.HTRANS    <= HTRANS_IDLE;
    ahb_vif.drv_cb.HADDR     <= '0;
    ahb_vif.drv_cb.HWRITE    <= 1'b0;
    ahb_vif.drv_cb.HSIZE     <= HSIZE_WORD;
    ahb_vif.drv_cb.HBURST    <= HBURST_SINGLE;
    ahb_vif.drv_cb.HPROT     <= 4'b0011;
    ahb_vif.drv_cb.HMASTLOCK <= 1'b0;
    ahb_vif.drv_cb.HWDATA    <= '0;
  endfunction: drive_reset_values

endclass: ahb_driver
