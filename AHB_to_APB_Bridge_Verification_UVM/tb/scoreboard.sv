`uvm_analysis_imp_decl(_ahb)
`uvm_analysis_imp_decl(_apb)

class scoreboard extends uvm_scoreboard;
  `uvm_component_utils(scoreboard)

  uvm_analysis_imp_ahb #(ahb_transaction, scoreboard) ahb_item_collected_export;
  uvm_analysis_imp_apb #(apb_transaction, scoreboard) apb_item_collected_export;

  env_cfg cfg;

  local apb_transaction  apb_q[$];  // APB transfers waiting for their AHB beat
  local data_t           ref_mem[NUM_SLAVES][int unsigned]; // reference memory of every slave (key = word index, value = data)
  local int unsigned     ahb_cnt;   // AHB beats checked (base_test uses it to detect a test without traffic)

  function int unsigned get_ahb_cnt();
    return ahb_cnt;
  endfunction: get_ahb_cnt

  // Drop every APB transfer which is waiting for its AHB beat (call it after a reset in the middle of a test)
  function void flush_pending();
    apb_q.delete();
  endfunction: flush_pending

  function new(string name="scoreboard", uvm_component parent);
    super.new(name,parent);
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ahb_item_collected_export = new("ahb_item_collected_export", this);
    apb_item_collected_export = new("apb_item_collected_export", this);
    if(!uvm_config_db#(env_cfg)::get(this,"","env_cfg", cfg))
      `uvm_fatal(get_type_name(),$sformatf("Failed to get env_cfg from uvm_config_db. Please check!"))
  endfunction: build_phase

  // Write an APB transfer to the scoreboard. It is called by the APB monitor when a transfer is done (PSLVERR and PRDATA are valid).
  virtual function void write_apb(apb_transaction xact);
    apb_q.push_back(xact);
  endfunction: write_apb

  // Write an AHB transfer to the scoreboard. It is called by the AHB monitor when a beat is done (HRESP and HRDATA are valid).
  virtual function void write_ahb(ahb_transaction xact);
    int slave_idx = get_slave_idx(xact.addr);
    ahb_cnt++;
    if(slave_idx < 0) check_unmapped(xact);
    else check_mapped(xact, slave_idx);
  endfunction: write_ahb

  // Address outside every slave: ERROR response, nothing on APB 
  local function void check_unmapped(ahb_transaction xact);
    if(apb_q.size() != 0)
      `uvm_error(get_type_name(), $sformatf("unmapped addr = %08h: %0d APB transfer(s) pending, expected none",
        xact.addr, apb_q.size()))
    if(xact.resp[0] != HRESP_ERROR)
      `uvm_error(get_type_name(), $sformatf("unmapped addr = %08h: HRESP exp = ERROR got = %s", 
        xact.addr, xact.resp[0].name()))
  endfunction: check_unmapped

  local function void check_mapped(ahb_transaction xact, int slave_idx);
    apb_transaction      apb_xact;
    bit[SLAVE_ABITS-1:0] paddr   = calc_paddr(xact.addr);
    bit                  is_wr   = (xact.xact_type == ahb_transaction::WRITE);
    strb_t               strb    = calc_pstrb(xact.xfer_size, xact.addr);
    data_t               mask    = strb_to_mask(strb);
    bit                  exp_err = cfg.apb_cfg_h[slave_idx].is_err_addr(paddr);
    string               tag     = $sformatf("%s addr = %08h", is_wr ? "WR" : "RD", xact.addr);
    data_t               exp_data;

    if(apb_q.size() == 0) begin
      `uvm_error(get_type_name(),$sformatf("%s: AHB beat done but no APB transfer",tag))
      return;
    end
    apb_xact = apb_q.pop_front();

    // Transfer on APB side 
    if(apb_xact.slave_idx != slave_idx)
      `uvm_error(get_type_name(),$sformatf("%s PSEL exp = %0d got = %0d", 
        tag, slave_idx, apb_xact.slave_idx))
    if(apb_xact.addr != paddr)
      `uvm_error(get_type_name(),$sformatf("%s PADDR exp = %03h got = %03h", 
        tag, paddr, apb_xact.addr))
    if((apb_xact.xact_type == apb_transaction::WRITE) != is_wr)
      `uvm_error(get_type_name(),$sformatf("%s PWRITE exp = %0b got = %0b", 
        tag, is_wr, apb_xact.xact_type == apb_transaction::WRITE))
    if(apb_xact.pprot != calc_pprot(xact.prot))
      `uvm_error(get_type_name(),$sformatf("%s PPROT exp = %03b got = %03b",
        tag, calc_pprot(xact.prot), apb_xact.pprot))
    if(apb_xact.slverr != exp_err)
      `uvm_error(get_type_name(),$sformatf("%s PSLVERR exp = %0b got = %0b",
        tag, exp_err, apb_xact.slverr))

    // Response on AHB side 
    if((xact.resp[0] == HRESP_ERROR) != exp_err)
      `uvm_error(get_type_name(),$sformatf("%s HRESP exp = %s got = %s", 
        tag, exp_err ? "ERROR" : "OKAY", xact.resp[0].name()))

    if(is_wr) begin
      if(apb_xact.pstrb != strb)
        `uvm_error(get_type_name(),$sformatf("%s PSTRB exp = %04b got = %04b",
          tag, strb, apb_xact.pstrb))
      if((apb_xact.wdata & mask) != (xact.wdata[0] & mask))
        `uvm_error(get_type_name(),$sformatf("%s PWDATA exp = %08h got = %08h mask = %08h", 
          tag, xact.wdata[0], apb_xact.wdata, mask))
      if(!exp_err) ref_write(slave_idx, paddr, xact.wdata[0], mask);
    end
    else begin
      exp_data = ref_read(slave_idx, paddr);
      if(apb_xact.pstrb != '0)
        `uvm_error(get_type_name(),$sformatf("%s PSTRB (read) exp = 0000 got = %04b", 
          tag, apb_xact.pstrb))
      if(apb_xact.rdata != exp_data)
        `uvm_error(get_type_name(),$sformatf("%s slave PRDATA exp = %08h got = %08h", 
          tag,exp_data, apb_xact.rdata))
      // HRDATA is only valid when the transfer is OKAY 
      if(!exp_err && (xact.rdata[0] & mask) != (exp_data & mask))
        `uvm_error(get_type_name(),$sformatf("%s HRDATA exp = %08h got = %08h mask = %08h",
          tag,exp_data, xact.rdata[0],mask))
    end
  endfunction: check_mapped

  // Reference memory of slave 
  local function data_t ref_read(int slave_idx, bit[SLAVE_ABITS-1:0] paddr);
    int unsigned widx = paddr[SLAVE_ABITS-1:2];
    if(ref_mem[slave_idx].exists(widx)) 
      return ref_mem[slave_idx][widx];
    return cfg.apb_cfg_h[slave_idx].get_init_data(paddr);
  endfunction: ref_read

  local function void ref_write(int slave_idx, bit[SLAVE_ABITS-1:0] paddr, data_t wdata, data_t mask);
    data_t cur = ref_read(slave_idx, paddr);
    ref_mem[slave_idx][paddr[SLAVE_ABITS-1:2]] = (cur & ~mask) | (wdata & mask);
  endfunction: ref_write

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if(apb_q.size() != 0)
      `uvm_error(get_type_name(), $sformatf("%0d APB transfer(s) have no AHB beat", apb_q.size()))
  endfunction: check_phase

endclass: scoreboard
