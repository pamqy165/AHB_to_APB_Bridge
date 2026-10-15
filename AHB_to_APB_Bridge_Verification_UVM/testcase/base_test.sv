/** Base test: build env_cfg + env, run test_body() under an objection, print TEST PASSED / TEST FAILED.
    A derived test only overrides configure_cfg() (optional) and test_body(). */
class base_test extends uvm_test;
  `uvm_component_utils(base_test)

  local string msg = "[BRIDGE_TB][BASE_TEST]";

  env_cfg cfg;
  env     env_h;

  function new(string name="base_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    uvm_top.set_timeout(10ms, 0);

    cfg = env_cfg::type_id::create("cfg");
    configure_cfg();
    uvm_config_db#(env_cfg)::set(this,"env","env_cfg",cfg);
    env_h = env::type_id::create("env", this);
  endfunction: build_phase

  /** Override to change ahb_cfg / apb_cfg before the env is built */
  virtual function void configure_cfg();
  endfunction: configure_cfg

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    uvm_top.print_topology();
  endfunction: end_of_elaboration_phase

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this, "test_body");
    test_body();
    phase.drop_objection(this, "test_body");
  endtask: run_phase

  /** Stimulus of the test: start sequences on env_h.ahb_agt.sequencer */
  virtual task test_body();
    `uvm_warning(msg,"base_test has no stimulus")
  endtask: test_body

  virtual function void report_phase(uvm_phase phase);
    uvm_report_server svr = uvm_report_server::get_server();
    int unsigned      err_cnt = svr.get_severity_count(UVM_ERROR) + svr.get_severity_count(UVM_FATAL);
    bit               has_xact = (env_h.sb != null) ? (env_h.sb.get_ahb_cnt() > 0) : 1'b1;
    super.report_phase(phase);

    if(err_cnt == 0 && has_xact) $display("[%0s] TEST PASSED", get_type_name());
    else begin
      if(!has_xact) $display("[%0s] No AHB beat is checked", get_type_name());
      $display("[%0s] TEST FAILED (%0d UVM_ERROR/UVM_FATAL)", get_type_name(), err_cnt);
    end
  endfunction: report_phase

endclass: base_test
