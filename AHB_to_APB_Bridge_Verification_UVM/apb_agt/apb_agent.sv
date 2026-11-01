class apb_agent extends uvm_agent;
  `uvm_component_utils(apb_agent)

  apb_cfg        cfg;
  virtual apb_if apb_vif;
  apb_monitor    monitor;
  apb_driver     driver;
  apb_sequencer  sequencer;

  uvm_analysis_port #(apb_transaction) item_observed_port;

  function new(string name="apb_agent", uvm_component parent);
    super.new(name,parent);
    item_observed_port = new("item_observed_port", this);
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    if(!uvm_config_db#(apb_cfg)::get(this,"","apb_cfg",cfg))
      `uvm_fatal(get_type_name(),$sformatf("No apb_cfg for %s. Please check!",get_full_name()))
    cfg.check_cfg();
    if(!uvm_config_db#(virtual apb_if)::get(this,"","apb_vif",apb_vif))
      `uvm_fatal(get_type_name(),$sformatf("No apb_vif for %s. Please check!",get_full_name()))
    
    is_active = cfg.is_active;

    if(is_active == UVM_ACTIVE) begin
      `uvm_info(get_type_name(),$sformatf("Slave %0d: ACTIVE agent is configured", cfg.slave_idx), UVM_LOW)
      driver    = apb_driver::type_id::create("driver", this);
      sequencer = apb_sequencer::type_id::create("sequencer", this);
      monitor = apb_monitor::type_id::create("monitor", this);

      uvm_config_db#(apb_cfg)::set(this,"driver","apb_cfg",cfg);
      uvm_config_db#(apb_cfg)::set(this,"monitor","apb_cfg",cfg);
      uvm_config_db#(virtual apb_if)::set(this,"driver","apb_vif",apb_vif);
      uvm_config_db#(virtual apb_if)::set(this,"monitor","apb_vif",apb_vif);
    end
    else begin
      `uvm_info(get_type_name(),$sformatf("Slave %0d: PASSIVE agent is configured", cfg.slave_idx), UVM_LOW)
      monitor = apb_monitor::type_id::create("monitor", this);
      uvm_config_db#(apb_cfg)::set(this,"monitor","apb_cfg",cfg);
      uvm_config_db#(virtual apb_if)::set(this,"monitor","apb_vif",apb_vif);
    end
  endfunction: build_phase

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    monitor.item_observed_port.connect(item_observed_port);
    if(is_active == UVM_ACTIVE)
      driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction: connect_phase

endclass: apb_agent
