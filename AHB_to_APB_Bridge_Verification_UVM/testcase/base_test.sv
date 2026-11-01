// Base class of every test:
//   - gets the interfaces from the testbench, creates the env_cfg and the env, passes them to the env
//   - holds the objection while the scenario runs
//   - prints TEST PASSED / TEST FAILED at the end (regress.pl looks for these words)
// A test only overrides configure_cfg() (to change the cfg) and run_scenario() (to start sequences).
class base_test extends uvm_test;
  `uvm_component_utils(base_test)

  virtual ahb_if ahb_vif;
  virtual apb_if apb_vif[NUM_SLAVES];
  env_cfg        cfg;
  env            env_h;

  function new(string name="base_test", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  // Test classes override this to change the cfg. It is called before the env is created
  virtual function void configure_cfg();
  endfunction: configure_cfg

  // Test classes override this to start sequences. The test ends when it returns
  virtual task run_scenario();
  endtask: run_scenario

  // Build phase: the interfaces come from the testbench, the cfg and the interfaces go down to the env
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    if(!uvm_config_db#(virtual ahb_if)::get(this,"","ahb_vif",ahb_vif))
      `uvm_fatal(get_type_name(),"Failed to get ahb_vif from uvm_config_db. Please check!")
    foreach(apb_vif[idx])
      if(!uvm_config_db#(virtual apb_if)::get(this,"",$sformatf("apb_vif_%0d",idx),apb_vif[idx]))
        `uvm_fatal(get_type_name(),$sformatf("Failed to get apb_vif_%0d from uvm_config_db. Please check!",idx))

    cfg = env_cfg::type_id::create("cfg");
    configure_cfg();
    `uvm_info(get_type_name(),$sformatf("env_cfg:\n%s",cfg.sprint()),UVM_MEDIUM)

    uvm_config_db#(env_cfg)::set(this,"env","env_cfg",cfg);
    uvm_config_db#(virtual ahb_if)::set(this,"env","ahb_vif",ahb_vif);
    foreach(apb_vif[idx])
      uvm_config_db#(virtual apb_if)::set(this,"env",$sformatf("apb_vif_%0d",idx),apb_vif[idx]);

    env_h = env::type_id::create("env", this);

    // Safety net: if the DUT hangs and a sequence waits for ever, the simulation still ends
    uvm_top.set_timeout(1ms, 0);
  endfunction: build_phase

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this, "test is running");
    phase.phase_done.set_drain_time(this, 50ns);   // let the monitors and the scoreboard finish the last beat
    run_scenario();
    phase.drop_objection(this, "test is done");
  endtask: run_phase

  // Send one read and wait until it is completed on the bus
  task do_read(addr_t addr, hsize_e hsize = HSIZE_WORD, hburst_e hburst = HBURST_SINGLE);
    ahb_read_sequence seq = ahb_read_sequence::type_id::create("read_seq");
    seq.start_addr = addr;
    seq.hsize      = hsize;
    seq.hburst     = hburst;
    seq.start(env_h.ahb_agt.sequencer);
  endtask: do_read

  // Send one single-beat write and wait until it is completed on the bus
  task do_write(addr_t addr, data_t data, hsize_e hsize = HSIZE_WORD);
    ahb_write_sequence seq = ahb_write_sequence::type_id::create("write_seq");
    seq.start_addr  = addr;
    seq.hsize       = hsize;
    seq.wdata_list  = new[1];
    seq.wdata_list[0] = data;
    seq.start(env_h.ahb_agt.sequencer);
  endtask: do_write

  // The result of the test is the number of UVM errors (the scoreboard reports its failures as errors)
  virtual function void report_phase(uvm_phase phase);
    uvm_report_server svr = uvm_report_server::get_server();
    int unsigned      err_cnt = svr.get_severity_count(UVM_ERROR) + svr.get_severity_count(UVM_FATAL);
    bit               no_traffic = (env_h.sb != null) && (env_h.sb.get_ahb_cnt() == 0);
    super.report_phase(phase);
    if(err_cnt == 0 && !no_traffic) `uvm_info("RESULT","TEST PASSED",UVM_NONE)
    else                            `uvm_info("RESULT","TEST FAILED",UVM_NONE)
  endfunction: report_phase

endclass: base_test
