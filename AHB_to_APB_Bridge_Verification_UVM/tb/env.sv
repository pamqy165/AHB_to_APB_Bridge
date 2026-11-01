class env extends uvm_env;
  `uvm_component_utils(env)

  env_cfg        cfg;
  virtual ahb_if ahb_vif;
  virtual apb_if apb_vif[NUM_SLAVES];

  ahb_agent  ahb_agt;
  apb_agent  apb_agt[NUM_SLAVES];
  scoreboard sb;
  coverage   cov;

  function new(string name="env", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db#(env_cfg)::get(this,"","env_cfg",cfg))
      `uvm_fatal(get_type_name(),"Failed to get env_cfg from uvm_config_db. Please check!")
    cfg.check_cfg();

    // The AHB agent gets the AHB interface and the AHB configuration object.
    if(!uvm_config_db#(virtual ahb_if)::get(this,"", "ahb_vif", ahb_vif))
      `uvm_fatal(get_type_name(),"Failed to get ahb_vif from uvm_config_db. Please check!")
    uvm_config_db#(virtual ahb_if)::set(this, "ahb_agt", "ahb_vif", ahb_vif);
    uvm_config_db#(ahb_cfg)::set(this, "ahb_agt", "ahb_cfg", cfg.ahb_cfg_h);
    ahb_agt = ahb_agent::type_id::create("ahb_agt", this);

    // The APB agents get the APB interfaces and the APB configuration objects.
    foreach(apb_agt[idx]) begin
      string agt_name = $sformatf("apb_agt_%0d", idx);
      if(!uvm_config_db#(virtual apb_if)::get(this,"",$sformatf("apb_vif_%0d", idx), apb_vif[idx]))
        `uvm_fatal(get_type_name(),$sformatf("Failed to get apb_vif_%0d from uvm_config_db. Please check!", idx))
      uvm_config_db#(virtual apb_if)::set(this, agt_name, "apb_vif", apb_vif[idx]);
      uvm_config_db#(apb_cfg)::set(this, agt_name, "apb_cfg", cfg.apb_cfg_h[idx]);
      apb_agt[idx] = apb_agent::type_id::create(agt_name, this);
    end

    // The scoreboard and coverage get the env_cfg object.
    if(cfg.has_scoreboard) begin
      uvm_config_db#(env_cfg)::set(this,"sb", "env_cfg", cfg);
      sb = scoreboard::type_id::create("sb", this);
    end
    if(cfg.has_coverage) 
      cov = coverage::type_id::create("cov", this);
  endfunction: build_phase

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if(cfg.has_scoreboard) begin
      ahb_agt.item_observed_port.connect(sb.ahb_item_collected_export);
      foreach(apb_agt[idx]) 
        apb_agt[idx].item_observed_port.connect(sb.apb_item_collected_export);
    end
    if(cfg.has_coverage) begin
      ahb_agt.item_observed_port.connect(cov.ahb_item_collected_export);
      foreach(apb_agt[idx]) 
        apb_agt[idx].item_observed_port.connect(cov.apb_item_collected_export);
    end
  endfunction: connect_phase

endclass: env
