`uvm_analysis_imp_decl(_ahb)
`uvm_analysis_imp_decl(_apb)

/** End-to-end checker:
      AHB beat (after data phase) -> expected APB transfer + expected HRESP / HRDATA
    An APB transfer is always completed before the AHB beat which causes it,
    so APB transfers are queued and popped when the AHB beat arrives. */
class scoreboard extends uvm_scoreboard;
  `uvm_component_utils(scoreboard)

  local string msg = "[BRIDGE_TB][SCOREBOARD]";

  uvm_analysis_imp_ahb #(ahb_transaction, scoreboard) ahb_imp;
  uvm_analysis_imp_apb #(apb_transaction, scoreboard) apb_imp;

  env_cfg cfg;

  local apb_transaction  apb_q[$];
  local data_t           ref_mem[NUM_SLAVES][int unsigned];

  local int unsigned     ahb_cnt;
  local int unsigned     apb_cnt;
  local int unsigned     err_resp_cnt;
  local int unsigned     pass_cnt;
  local int unsigned     fail_cnt;

  function new(string name="scoreboard", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ahb_imp = new("ahb_imp", this);
    apb_imp = new("apb_imp", this);
    if(!uvm_config_db#(env_cfg)::get(this,"","env_cfg",cfg))
      `uvm_fatal(get_type_name(),$sformatf("Failed to get env_cfg from uvm_config_db. Please check!"))
  endfunction: build_phase

  /** APB transfer: just keep it until the AHB beat arrives */
  virtual function void write_apb(apb_transaction t);
    apb_cnt++;
    apb_q.push_back(t);
  endfunction: write_apb

  /** AHB beat */
  virtual function void write_ahb(ahb_transaction t);
    int slave_idx = get_slave_idx(t.addr);
    ahb_cnt++;
    if(t.resp[0]) err_resp_cnt++;
    if(slave_idx < 0) check_unmapped(t);
    else              check_mapped(t, slave_idx);
  endfunction: write_ahb

  /** Address outside every slave: ERROR response, nothing on APB */
  local function void check_unmapped(ahb_transaction t);
    do_check(apb_q.size() == 0, "unmapped: no APB transfer",
             $sformatf("addr=%08h pending APB transfers=%0d",t.addr,apb_q.size()));
    do_check(t.resp[0] == 1'b1, "unmapped: HRESP = ERROR",
             $sformatf("addr=%08h HRESP=%0b",t.addr,t.resp[0]));
  endfunction: check_unmapped

  local function void check_mapped(ahb_transaction t, int slave_idx);
    apb_transaction        apb;
    bit[SLAVE_ABITS-1:0]   paddr  = calc_paddr(t.addr);
    bit                    is_wr  = (t.xact_type == ahb_transaction::WRITE);
    strb_t                 strb   = calc_pstrb(t.xfer_size, t.addr);
    data_t                 mask   = strb_to_mask(strb);
    bit                    exp_err= cfg.apb_cfg_h[slave_idx].is_err_addr(paddr);
    string                 tag    = $sformatf("%s addr=%08h",is_wr ? "WR" : "RD", t.addr);
    data_t                 exp_data;

    if(apb_q.size() == 0) begin
      do_check(0, "APB transfer exist", $sformatf("%s: AHB beat done but no APB transfer",tag));
      return;
    end
    apb = apb_q.pop_front();

    /** Transfer on APB side */
    do_check(apb.slave_idx == slave_idx, "PSEL", $sformatf("%s exp=%0d got=%0d",tag,slave_idx,apb.slave_idx));
    do_check(apb.addr == paddr, "PADDR", $sformatf("%s exp=%03h got=%03h",tag,paddr,apb.addr));
    do_check((apb.xact_type == apb_transaction::WRITE) == is_wr, "PWRITE", tag);
    do_check(apb.pprot == calc_pprot(t.prot), "PPROT",
             $sformatf("%s exp=%03b got=%03b",tag,calc_pprot(t.prot),apb.pprot));
    do_check(apb.slverr == exp_err, "PSLVERR", $sformatf("%s exp=%0b got=%0b",tag,exp_err,apb.slverr));

    /** Response on AHB side */
    do_check(t.resp[0] == exp_err, "HRESP", $sformatf("%s exp=%0b got=%0b",tag,exp_err,t.resp[0]));

    if(is_wr) begin
      do_check(apb.pstrb == strb, "PSTRB", $sformatf("%s exp=%04b got=%04b",tag,strb,apb.pstrb));
      do_check((apb.wdata & mask) == (t.wdata[0] & mask), "PWDATA",
               $sformatf("%s exp=%08h got=%08h mask=%08h",tag,t.wdata[0],apb.wdata,mask));
      if(!exp_err) ref_write(slave_idx, paddr, t.wdata[0], mask);
    end
    else begin
      exp_data = ref_read(slave_idx, paddr);
      do_check(apb.pstrb == '0, "PSTRB (read)", $sformatf("%s got=%04b",tag,apb.pstrb));
      do_check(apb.rdata == exp_data, "slave PRDATA",
               $sformatf("%s exp=%08h got=%08h",tag,exp_data,apb.rdata));
      /** HRDATA is only valid when the transfer is OKAY */
      if(!exp_err)
        do_check((t.rdata[0] & mask) == (exp_data & mask), "HRDATA",
                 $sformatf("%s exp=%08h got=%08h mask=%08h",tag,exp_data,t.rdata[0],mask));
    end
  endfunction: check_mapped

  /** Reference memory of slave */
  local function data_t ref_read(int slave_idx, bit[SLAVE_ABITS-1:0] paddr);
    int unsigned widx = paddr[SLAVE_ABITS-1:2];
    if(ref_mem[slave_idx].exists(widx)) return ref_mem[slave_idx][widx];
    return cfg.apb_cfg_h[slave_idx].get_init_data(paddr);
  endfunction: ref_read

  local function void ref_write(int slave_idx, bit[SLAVE_ABITS-1:0] paddr, data_t wdata, data_t mask);
    data_t cur = ref_read(slave_idx, paddr);
    ref_mem[slave_idx][paddr[SLAVE_ABITS-1:2]] = (cur & ~mask) | (wdata & mask);
  endfunction: ref_write

  local function void do_check(bit cond, string name, string info);
    if(cond) begin
      pass_cnt++;
      `uvm_info(msg,$sformatf("[PASS] %s : %s",name,info),UVM_HIGH)
    end
    else begin
      fail_cnt++;
      `uvm_error(msg,$sformatf("[FAIL] %s : %s",name,info))
    end
  endfunction: do_check

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if(apb_q.size() != 0)
      `uvm_error(msg,$sformatf("%0d APB transfer(s) have no AHB beat",apb_q.size()))
  endfunction: check_phase

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info(msg,$sformatf("\n=====================================================\n  AHB beats : %0d (ERROR resp: %0d)\n  APB xfers : %0d\n  PASS      : %0d\n  FAIL      : %0d\n  RESULT    : %s\n=====================================================",
              ahb_cnt, err_resp_cnt, apb_cnt, pass_cnt, fail_cnt,
              (fail_cnt == 0 && ahb_cnt > 0) ? "ALL CHECKS PASSED" : "FAILED"),UVM_LOW)
  endfunction: report_phase

endclass: scoreboard
