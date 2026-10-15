class env extends uvm_env;
  `uvm_component_utils(env)

  local string msg = "[BRIDGE_TB][ENV]";

  env_cfg    cfg;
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
      `uvm_fatal(get_type_name(),$sformatf("Failed to get env_cfg from uvm_config_db. Please check!"))

    /** One AHB master agent */
    uvm_config_db#(ahb_cfg)::set(this,"ahb_agt","ahb_cfg",cfg.ahb_cfg_h);
    ahb_agt = ahb_agent::type_id::create("ahb_agt", this);

    /** One APB agent instance per slave, every instance has its own apb_cfg / apb_if */
    foreach(apb_agt[idx]) begin
      uvm_config_db#(apb_cfg)::set(this,$sformatf("apb_agt_%0d",idx),"apb_cfg",cfg.apb_cfg_h[idx]);
      apb_agt[idx] = apb_agent::type_id::create($sformatf("apb_agt_%0d",idx), this);
    end

    if(cfg.has_scoreboard) begin
      uvm_config_db#(env_cfg)::set(this,"sb","env_cfg",cfg);
      sb = scoreboard::type_id::create("sb", this);
    end
    if(cfg.has_coverage) cov = coverage::type_id::create("cov", this);
  endfunction: build_phase

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if(cfg.has_scoreboard) begin
      ahb_agt.ap.connect(sb.ahb_imp);
      foreach(apb_agt[idx]) apb_agt[idx].ap.connect(sb.apb_imp);
    end
    if(cfg.has_coverage) begin
      ahb_agt.ap.connect(cov.ahb_imp);
      foreach(apb_agt[idx]) apb_agt[idx].ap.connect(cov.apb_imp);
    end
  endfunction: connect_phase

endclass: env
