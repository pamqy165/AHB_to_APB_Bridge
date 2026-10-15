class ahb_transaction extends uvm_sequence_item;
  typedef enum bit {
       WRITE = 1
      ,READ  = 0
  } xact_type_enum;

  /** Stimulus */
  rand addr_t              addr;         // start address of the (burst) transfer
  rand xact_type_enum      xact_type;
  rand hsize_e             xfer_size;    // byte / half / word
  rand hburst_e            burst_type;
  rand bit[3:0]            prot;
  rand int unsigned        len;          // number of beats
  rand data_t              wdata[];      // one entry per beat
  rand bit                 unmapped;     // 1: address outside all APB slave regions
  rand int unsigned        idle_cycles;  // IDLE cycles inserted before the first beat
  bit                      lock;

  /** Observed by driver / monitor */
  data_t                   rdata[];
  bit                      resp[];       // 0: OKAY, 1: ERROR

  `uvm_object_utils_begin (ahb_transaction)
    `uvm_field_enum       (xact_type_enum ,xact_type   ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_enum       (hsize_e ,xfer_size          ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_enum       (hburst_e ,burst_type        ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (addr                        ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (prot                        ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (lock                        ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (len                         ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (unmapped                    ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (idle_cycles                 ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_array_int  (wdata                       ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_array_int  (rdata                       ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_array_int  (resp                        ,UVM_ALL_ON |UVM_HEX )
  `uvm_object_utils_end

  /** Number of beats */
  constraint c_len {
    (burst_type == HBURST_SINGLE)                         -> len == 1;
    (burst_type == HBURST_INCR)                           -> len inside {[1:16]};
    (burst_type == HBURST_WRAP4  || burst_type == HBURST_INCR4)  -> len == 4;
    (burst_type == HBURST_WRAP8  || burst_type == HBURST_INCR8)  -> len == 8;
    (burst_type == HBURST_WRAP16 || burst_type == HBURST_INCR16) -> len == 16;
    wdata.size() == len;
  }

  /** Address must be aligned to the transfer size */
  constraint c_align {
    (addr & ((1 << xfer_size) - 1)) == 0;
  }

  /** INCR burst must not cross a 1KB boundary (AHB spec) */
  constraint c_1kb {
    !(burst_type inside {HBURST_WRAP4, HBURST_WRAP8, HBURST_WRAP16}) ->
      (addr[9:0] + (len << xfer_size)) <= 11'h400;
  }

  /** Address region: one of the APB slave or outside */
  constraint c_addr_map {
    if (!unmapped) {
      addr[ADDR_WIDTH-1:SLAVE_ABITS] inside {SLAVE_ABASE[0][ADDR_WIDTH-1:SLAVE_ABITS],
                                             SLAVE_ABASE[1][ADDR_WIDTH-1:SLAVE_ABITS],
                                             SLAVE_ABASE[2][ADDR_WIDTH-1:SLAVE_ABITS],
                                             SLAVE_ABASE[3][ADDR_WIDTH-1:SLAVE_ABITS]};
    }
    else {
      !(addr[ADDR_WIDTH-1:SLAVE_ABITS] inside {SLAVE_ABASE[0][ADDR_WIDTH-1:SLAVE_ABITS],
                                               SLAVE_ABASE[1][ADDR_WIDTH-1:SLAVE_ABITS],
                                               SLAVE_ABASE[2][ADDR_WIDTH-1:SLAVE_ABITS],
                                               SLAVE_ABASE[3][ADDR_WIDTH-1:SLAVE_ABITS]});
    }
  }

  /** Distribution knobs (test can turn off with constraint_mode(0)) */
  constraint c_unmapped_dist { unmapped    dist {0 := 9, 1 := 1}; }
  constraint c_idle_dist     { idle_cycles dist {0 := 70, [1:3] :/ 30}; }

  function new(string name="ahb_transaction");
    super.new(name);
  endfunction: new

  /** Address / HTRANS of beat idx */
  function addr_t get_beat_addr(int beat_idx);
    return calc_beat_addr(addr, xfer_size, burst_type, beat_idx);
  endfunction: get_beat_addr

  function htrans_e get_beat_trans(int beat_idx);
    return (beat_idx == 0) ? HTRANS_NONSEQ : HTRANS_SEQ;
  endfunction: get_beat_trans

  /** Allocate result arrays before the driver stores the response */
  function void init_result();
    rdata = new[len];
    resp  = new[len];
  endfunction: init_result

endclass: ahb_transaction
