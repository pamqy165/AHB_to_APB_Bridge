class apb_agent extends uvm_agent;
  `uvm_component_utils(apb_agent)

  local string msg = "[APB_VIP][APB_AGENT]";

  apb_cfg        cfg;
  virtual apb_if apb_vif;
  apb_monitor    monitor;
  apb_driver     driver;
  apb_sequencer  sequencer;

  /** Forward from monitor, connect scoreboard / coverage to this port */
  uvm_analysis_port #(apb_transaction) ap;

  function new(string name="apb_agent", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    string vif_name;
    super.build_phase(phase);

    /** Every instance must get its own apb_cfg (env sets it) */
    if(!uvm_config_db#(apb_cfg)::get(this,"","apb_cfg",cfg))
      `uvm_fatal(msg,$sformatf("No apb_cfg for %s. Please check!",get_full_name()))
    is_active = cfg.is_active;

    /** Testbench top sets the interface of slave N with the name apb_vif_N */
    vif_name = $sformatf("apb_vif_%0d",cfg.slave_idx);
    if(!uvm_config_db#(virtual apb_if)::get(null,"*",vif_name,apb_vif))
      `uvm_fatal(msg,$sformatf("Failed to get %s from uvm_config_db. Please check!",vif_name))

    uvm_config_db#(apb_cfg)::set(this,"*","apb_cfg",cfg);
    uvm_config_db#(virtual apb_if)::set(this,"*","apb_vif",apb_vif);

    if(is_active == UVM_ACTIVE) begin
      `uvm_info(get_type_name(),$sformatf("Slave %0d: active agent is configued",cfg.slave_idx),UVM_LOW)
      driver = apb_driver::type_id::create("driver", this);
      sequencer = apb_sequencer::type_id::create("sequencer", this);
      monitor = apb_monitor::type_id::create("monitor", this);
    end
    else begin
      `uvm_info(get_type_name(),$sformatf("Slave %0d: passive agent is configued",cfg.slave_idx),UVM_LOW)
      monitor = apb_monitor::type_id::create("monitor", this);
    end

  endfunction: build_phase

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    ap = monitor.ap;
    if(get_is_active() == UVM_ACTIVE) begin
      driver.seq_item_port.connect(sequencer.seq_item_export);
    end
  endfunction: connect_phase

endclass: apb_agent
