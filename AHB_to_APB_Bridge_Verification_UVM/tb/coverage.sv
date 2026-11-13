`uvm_analysis_imp_decl(_cov_ahb)
`uvm_analysis_imp_decl(_cov_apb)

class coverage extends uvm_component;
  `uvm_component_utils(coverage)

  uvm_analysis_imp_cov_ahb #(ahb_transaction, coverage) ahb_item_collected_export;
  uvm_analysis_imp_cov_apb #(apb_transaction, coverage) apb_item_collected_export;

  // Sampled values: AHB 
  local ahb_transaction::xact_type_enum cv_ahb_type;
  local hsize_e                         cv_ahb_size;
  local hburst_e                        cv_ahb_burst;
  local bit[1:0]                        cv_ahb_prot;      // HPROT[1:0] -> PPROT
  local bit[1:0]                        cv_ahb_offset;       // HADDR[1:0]
  local bit[2:0]                        cv_ahb_region;    // 0..NUM_SLAVES-1: slave, 4: unmapped
  local bit                             cv_ahb_resp;

  // Sampled values: APB 
  local int                             cv_apb_slave;
  local apb_transaction::xact_type_enum cv_apb_type;
  local bit                             cv_apb_err;
  local int unsigned                    cv_apb_wait;
  local strb_t                          cv_apb_strb;

  covergroup ahb_cg;
    option.per_instance = 1;
    cp_type : coverpoint cv_ahb_type {
      bins write = {ahb_transaction::WRITE};
      bins read  = {ahb_transaction::READ};
    }
    cp_size : coverpoint cv_ahb_size {
      bins size_8  = {HSIZE_BYTE};
      bins size_16 = {HSIZE_HALF};
      bins size_32 = {HSIZE_WORD};
    }
    cp_burst : coverpoint cv_ahb_burst {
      bins single = {HBURST_SINGLE};
      bins incr   = {HBURST_INCR};
      bins wrap4  = {HBURST_WRAP4};
      bins incr4  = {HBURST_INCR4};
      bins wrap8  = {HBURST_WRAP8};
      bins incr8  = {HBURST_INCR8};
      bins wrap16 = {HBURST_WRAP16};
      bins incr16 = {HBURST_INCR16};
    }
    cp_prot : coverpoint cv_ahb_prot {
      bins prot[] = {[0:3]};
    }
    cp_off : coverpoint cv_ahb_offset {
      bins off[] = {[0:3]};
    }
    cp_region : coverpoint cv_ahb_region {
      bins slave0   = {0};
      bins slave1   = {1};
      bins slave2   = {2};
      bins slave3   = {3};
      bins unmapped = {4};
    }
    cp_resp : coverpoint cv_ahb_resp {
      bins okay  = {0};
      bins error = {1};
    }

    x_type_size_region : cross cp_type, cp_size, cp_region;
    x_type_burst       : cross cp_type, cp_burst;
    x_type_prot        : cross cp_type, cp_prot;
    x_size_off         : cross cp_size, cp_off {
      ignore_bins half_unaligned = binsof(cp_size.size_16) && binsof(cp_off) intersect {1,3};
      ignore_bins word_unaligned = binsof(cp_size.size_32) && binsof(cp_off) intersect {1,2,3};
    }
    x_region_resp      : cross cp_region, cp_resp {
      ignore_bins unmapped_okay = binsof(cp_region.unmapped) && binsof(cp_resp.okay);
    }
  endgroup: ahb_cg

  covergroup apb_cg;
    option.per_instance = 1;
    cp_slave : coverpoint cv_apb_slave {
      bins slave[] = {[0:NUM_SLAVES-1]};
    }
    cp_type : coverpoint cv_apb_type {
      bins write = {apb_transaction::WRITE};
      bins read  = {apb_transaction::READ};
    }
    cp_err : coverpoint cv_apb_err {
      bins okay  = {0};
      bins error = {1};
    }
    cp_wait : coverpoint cv_apb_wait {
      bins wait_0    = {0};
      bins wait_1    = {1};
      bins wait_2    = {2};
      bins wait_3    = {3};
      bins wait_more = {[4:$]};
    }
    cp_strb : coverpoint cv_apb_strb {
      bins none     = {4'b0000};
      bins byte_[]  = {4'b0001, 4'b0010, 4'b0100, 4'b1000};
      bins half_[]  = {4'b0011, 4'b1100};
      bins word_    = {4'b1111};
    }

    x_slave_type : cross cp_slave, cp_type;
    x_slave_err  : cross cp_slave, cp_err;
    x_slave_wait : cross cp_slave, cp_wait;
    x_type_strb  : cross cp_type, cp_strb {
      ignore_bins read_strb  = binsof(cp_type.read)  && !binsof(cp_strb.none);
      ignore_bins write_none = binsof(cp_type.write) &&  binsof(cp_strb.none);
    }
  endgroup: apb_cg

  function new(string name="coverage", uvm_component parent);
    super.new(name,parent);
    ahb_cg = new();
    apb_cg = new();
  endfunction: new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ahb_item_collected_export = new("ahb_item_collected_export", this);
    apb_item_collected_export = new("apb_item_collected_export", this);
  endfunction: build_phase

  virtual function void write_cov_ahb(ahb_transaction xact);
    int slave_idx = get_slave_idx(xact.addr);
    cv_ahb_type   = xact.xact_type;
    cv_ahb_size   = xact.xfer_size;
    cv_ahb_burst  = xact.burst_type;
    cv_ahb_prot   = xact.prot[1:0];
    cv_ahb_offset = xact.addr[1:0];
    cv_ahb_region = (slave_idx < 0) ? 3'd4 : slave_idx[2:0];
    cv_ahb_resp   = (xact.resp[0] == HRESP_ERROR);
    ahb_cg.sample();
  endfunction: write_cov_ahb

  virtual function void write_cov_apb(apb_transaction xact);
    cv_apb_slave = xact.slave_idx;
    cv_apb_type  = xact.xact_type;
    cv_apb_err   = xact.slverr;
    cv_apb_wait  = xact.wait_cycles;
    cv_apb_strb  = xact.pstrb;
    apb_cg.sample();
  endfunction: write_cov_apb

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info(get_type_name(),$sformatf("AHB functional coverage = %0.2f%%", ahb_cg.get_inst_coverage()), UVM_LOW)
    `uvm_info(get_type_name(),$sformatf("APB functional coverage = %0.2f%%", apb_cg.get_inst_coverage()), UVM_LOW)
  endfunction: report_phase

endclass: coverage
