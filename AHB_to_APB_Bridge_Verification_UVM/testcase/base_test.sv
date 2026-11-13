// Base class of every test:
//   - gets the interfaces from the testbench, creates the env_cfg and the env, passes them to the env
//   - holds the objection while the scenario runs
//   - prints TEST PASSED / TEST FAILED at the end (regress.pl looks for these words)
// A test only overrides configure_cfg() (to change the cfg) and run_scenario() (to start sequences).
class base_test extends uvm_test;
  `uvm_component_utils(base_test)

  virtual reset_if rst_vif;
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

    if(!uvm_config_db#(virtual reset_if)::get(this,"","rst_vif",rst_vif))
      `uvm_fatal(get_type_name(),"Failed to get rst_vif from uvm_config_db. Please check!")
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

  // ------------------------------------------------------------------------------------------------
  // Helpers for the tests. Every task returns when its transactions are completed on the bus.
  // hprot      : HPROT value, negative = random
  // incr_beats : number of beats (1..16) of an HBURST_INCR burst, 0 = random
  // ------------------------------------------------------------------------------------------------

  // Reset in the middle of a test. Call it right after a clock edge (for example after @(ahb_vif.mon_cb))
  task do_reset(int unsigned cycles = 3);
    rst_vif.apply_reset(cycles);
  endtask: do_reset

  // Every output of the bridge must be idle and known (no X/Z)
  function void check_idle_outputs(string phase_name);
    if($isunknown({ahb_vif.mon_cb.HREADY, ahb_vif.mon_cb.HRESP, ahb_vif.mon_cb.HRDATA}))
      `uvm_error(get_type_name(), $sformatf("%s: X/Z on HREADYOUT/HRESP/HRDATA", phase_name))
    if(ahb_vif.mon_cb.HREADY !== 1'b1)
      `uvm_error(get_type_name(), $sformatf("%s: HREADYOUT exp = 1 got = %b", 
        phase_name, ahb_vif.mon_cb.HREADY))
    if(ahb_vif.mon_cb.HRESP !== 1'b0)
      `uvm_error(get_type_name(), $sformatf("%s: HRESP exp = 0 got = %b", 
        phase_name, ahb_vif.mon_cb.HRESP))
    if(ahb_vif.mon_cb.HRDATA !== '0)
      `uvm_error(get_type_name(), $sformatf("%s: HRDATA exp = 0 got = %08h", 
        phase_name, ahb_vif.mon_cb.HRDATA))
    foreach(apb_vif[idx]) begin
      if(apb_vif[idx].mon_cb.PSEL !== 1'b0)
        `uvm_error(get_type_name(), $sformatf("%s: PSEL of slave %0d exp = 0 got = %b", 
          phase_name, idx, apb_vif[idx].mon_cb.PSEL))
      if(apb_vif[idx].mon_cb.PENABLE !== 1'b0)
        `uvm_error(get_type_name(), $sformatf("%s: PENABLE (slave %0d) exp = 0 got = %b", 
          phase_name, idx, apb_vif[idx].mon_cb.PENABLE))
    end
  endfunction: check_idle_outputs

  // Send one read (a single beat or a burst)
  task do_read(addr_t addr, hsize_e hsize = HSIZE_WORD, hburst_e hburst = HBURST_SINGLE,
               int hprot = -1, int unsigned incr_beats = 0);
    ahb_read_sequence seq = ahb_read_sequence::type_id::create("read_seq");
    seq.start_addr = addr;
    seq.hsize      = hsize;
    seq.hburst     = hburst;
    seq.hprot      = hprot;
    seq.incr_beats = incr_beats;
    seq.start(env_h.ahb_agt.sequencer);
  endtask: do_read

  // Send one single-beat write
  task do_write(addr_t addr, data_t data, hsize_e hsize = HSIZE_WORD, int hprot = -1);
    ahb_write_sequence seq = ahb_write_sequence::type_id::create("write_seq");
    seq.start_addr  = addr;
    seq.hsize       = hsize;
    seq.hprot       = hprot;
    seq.wdata_list  = new[1];
    seq.wdata_list[0] = data;
    seq.start(env_h.ahb_agt.sequencer);
  endtask: do_write

  // Send one write burst. wdata has one word per beat
  task do_write_burst(addr_t addr, hsize_e hsize, hburst_e hburst, data_t wdata[],
                      int hprot = -1, int unsigned incr_beats = 0);
    ahb_write_sequence seq = ahb_write_sequence::type_id::create("write_burst_seq");
    seq.start_addr  = addr;
    seq.hsize       = hsize;
    seq.hburst      = hburst;
    seq.hprot       = hprot;
    seq.incr_beats  = incr_beats;
    seq.wdata_list  = wdata;
    seq.start(env_h.ahb_agt.sequencer);
  endtask: do_write_burst

  // Send one write (a single beat or a burst) with random data
  task do_write_random(addr_t addr, hsize_e hsize = HSIZE_WORD, hburst_e hburst = HBURST_SINGLE,
                       int hprot = -1, int unsigned incr_beats = 0);
    ahb_write_sequence seq = ahb_write_sequence::type_id::create("write_rand_seq");
    seq.start_addr  = addr;
    seq.hsize       = hsize;
    seq.hburst      = hburst;
    seq.hprot       = hprot;
    seq.incr_beats  = incr_beats;
    seq.start(env_h.ahb_agt.sequencer);
  endtask: do_write_random

  // Send invalid bus cycles (CYCLE_IDLE, CYCLE_BUSY or CYCLE_HSEL_LOW) with the address addr
  task do_invalid(addr_t addr, ahb_transaction::cycle_type_e cycle_type, int unsigned num_cycles = 1);
    ahb_invalid_cycle_sequence seq = ahb_invalid_cycle_sequence::type_id::create("invalid_seq");
    seq.start_addr = addr;
    seq.cycle_type = cycle_type;
    seq.num_cycles = num_cycles;
    seq.start(env_h.ahb_agt.sequencer);
  endtask: do_invalid

  // Send num_xacts random transactions. back_to_back = 0: wait for each one before sending the next
  task do_random(int unsigned num_xacts, bit back_to_back = 1);
    ahb_random_sequence seq = ahb_random_sequence::type_id::create("random_seq");
    seq.num_xacts    = num_xacts;
    seq.back_to_back = back_to_back;
    seq.start(env_h.ahb_agt.sequencer);
  endtask: do_random

  // Wait for num_clks clock cycles
  task idle_cycles(int unsigned num_clks = 1);
    repeat(num_clks) @(ahb_vif.mon_cb);
  endtask: idle_cycles

  // Turn the PSLVERR of one slave on or off at the word of offset "offset".
  // The scoreboard checks the last beat a little after the sequence returns, and it reads the same cfg,
  // so wait a few clocks before the cfg changes.
  task set_slave_error(int slave_idx, bit en, bit[SLAVE_ABITS-1:0] offset = 0);
    idle_cycles(2);
    cfg.apb_cfg_h[slave_idx].err_addr_en = en;
    cfg.apb_cfg_h[slave_idx].err_addr    = offset;
  endtask: set_slave_error

  // Fill d with num words: seed, seed+1, ... so every beat of a burst has a different value
  function void make_data(int unsigned num, data_t seed, output data_t d[]);
    d = new[num];
    foreach(d[i]) d[i] = seed + i;
  endfunction: make_data

  // The result of the test is the number of UVM errors (the scoreboard reports its failures as errors)
  virtual function void report_phase(uvm_phase phase);
    uvm_report_server svr = uvm_report_server::get_server();
    int unsigned      err_cnt = svr.get_severity_count(UVM_ERROR) + svr.get_severity_count(UVM_FATAL);
    bit               no_traffic = (env_h.sb != null) && (env_h.sb.get_ahb_cnt() == 0);
    super.report_phase(phase);
    if(err_cnt == 0 && !no_traffic) `uvm_info("RESULT","TEST PASSED",UVM_NONE)
    else `uvm_info("RESULT","TEST FAILED",UVM_NONE)
  endfunction: report_phase

endclass: base_test
