class ahb_agent extends uvm_agent;
  `uvm_component_utils(ahb_agent)

  virtual ahb_if ahb_vif;
  ahb_cfg        cfg;
  ahb_monitor    monitor;
  ahb_driver     driver;
  ahb_sequencer  sequencer;

  uvm_analysis_port #(ahb_transaction) item_observed_port;

  function new(string name="ahb_agent", uvm_component parent);
    super.new(name,parent);
    item_observed_port = new("item_observed_port", this);
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    if(!uvm_config_db#(virtual ahb_if)::get(this,"","ahb_vif",ahb_vif))
      `uvm_fatal(get_type_name(),"Cannot get virtual interface 'ahb_vif' from uvm_config_db")

    if(!uvm_config_db#(ahb_cfg)::get(this,"","ahb_cfg",cfg)) begin
      `uvm_info(get_type_name(),"No ahb_cfg found, use default", UVM_LOW)
      cfg = ahb_cfg::type_id::create("cfg");
    end
    
    is_active = cfg.is_active;

    if(is_active == UVM_ACTIVE) begin
      `uvm_info(get_type_name(),"Active agent is configured",UVM_LOW)
      driver    = ahb_driver::type_id::create("driver", this);
      monitor   = ahb_monitor::type_id::create("monitor", this);
      sequencer = ahb_sequencer::type_id::create("sequencer", this);

      uvm_config_db#(virtual ahb_if)::set(this,"driver","ahb_vif",ahb_vif);
      uvm_config_db#(virtual ahb_if)::set(this,"monitor","ahb_vif",ahb_vif);
    end
    else begin
      `uvm_info(get_type_name(),"Passive agent is configured",UVM_LOW)
      monitor = ahb_monitor::type_id::create("monitor", this);
      uvm_config_db#(virtual ahb_if)::set(this,"monitor","ahb_vif",ahb_vif);
    end

  endfunction: build_phase

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);

    monitor.item_observed_port.connect(item_observed_port);
    if(is_active == UVM_ACTIVE)
      driver.seq_item_port.connect(sequencer.seq_item_export);
      
  endfunction: connect_phase

endclass: ahb_agent
