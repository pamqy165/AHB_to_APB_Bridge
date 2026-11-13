class ahb_transaction extends uvm_sequence_item;

  function new(string name="ahb_transaction");
    super.new(name);
  endfunction: new
  
  typedef enum bit {
       WRITE = 1
      ,READ  = 0
  } xact_type_enum;

  // Kind of bus cycle. CYCLE_VALID is a normal transfer, the others are invalid cycles (no transfer):
  // IDLE, BUSY, or NONSEQ with HSEL = 0. They are used by ahb_invalid_cycle_sequence.
  typedef enum bit[1:0] {
       CYCLE_VALID    = 0
      ,CYCLE_IDLE     = 1
      ,CYCLE_BUSY     = 2
      ,CYCLE_HSEL_LOW = 3
  } cycle_type_e;

  rand addr_t              addr;
  rand xact_type_enum      xact_type;
  rand hsize_e             xfer_size;
  rand hburst_e            burst_type;
  rand bit[3:0]            prot;
  rand data_t              wdata[];
  rand bit                 unmapped;
  rand int unsigned        num_beats;

  bit                      lock;
  cycle_type_e             cycle_type = CYCLE_VALID;
  data_t                   rdata[];
  hresp_e                  resp[];
  htrans_e                 htrans;
  int unsigned             beat_index;

  `uvm_object_utils_begin (ahb_transaction)
    `uvm_field_int        (addr                        ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_enum       (xact_type_enum ,xact_type   ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_enum       (hsize_e ,xfer_size          ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_enum       (hburst_e ,burst_type        ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (prot                        ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_array_int  (wdata                       ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_int        (unmapped                    ,UVM_ALL_ON |UVM_DEC )
    `uvm_field_int        (num_beats                   ,UVM_ALL_ON |UVM_DEC )

    `uvm_field_int        (lock                        ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_enum       (cycle_type_e ,cycle_type    ,UVM_ALL_ON )
    `uvm_field_array_int  (rdata                       ,UVM_ALL_ON |UVM_HEX )
    `uvm_field_array_enum (hresp_e ,resp               ,UVM_ALL_ON )

    `uvm_field_enum       (htrans_e ,htrans            ,UVM_ALL_ON )
    `uvm_field_int        (beat_index                  ,UVM_ALL_ON |UVM_DEC )
  `uvm_object_utils_end


  constraint burst_num_beats_c {
    (burst_type == HBURST_SINGLE)                                 -> num_beats == 1;
    (burst_type == HBURST_INCR)                                   -> num_beats inside {[1:16]};
    (burst_type == HBURST_WRAP4  || burst_type == HBURST_INCR4)   -> num_beats == 4;
    (burst_type == HBURST_WRAP8  || burst_type == HBURST_INCR8)   -> num_beats == 8;
    (burst_type == HBURST_WRAP16 || burst_type == HBURST_INCR16)  -> num_beats == 16;

    wdata.size() == num_beats;
  }

  // Address must be aligned to the transfer size
  constraint addr_align_c {
    (addr & ((1 << xfer_size) - 1)) == 0;
  }

  // INCR burst must not cross a 1KB (2^10 byte) boundary (AHB spec)
  constraint IRCR_burst_c {
    !(burst_type inside { HBURST_WRAP4,
                          HBURST_WRAP8,
                          HBURST_WRAP16}) -> (addr[9:0] + (num_beats << xfer_size)) <= 11'h400;
  }

  // Address region: one of the APB slave or outside
  constraint addr_map_c {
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

  constraint unmapped_c     { unmapped    dist {0 := 9, 1 := 1}; }

  // Address / HTRANS of beat idx
  function addr_t get_beat_addr(int beat_idx);
    return calc_beat_addr(addr, xfer_size, burst_type, beat_idx);
  endfunction: get_beat_addr

  function htrans_e get_beat_trans(int beat_idx);
    if(cycle_type == CYCLE_IDLE) return HTRANS_IDLE;
    if(cycle_type == CYCLE_BUSY) return HTRANS_BUSY;
    return (beat_idx === 0) ? HTRANS_NONSEQ : HTRANS_SEQ;   // CYCLE_VALID, CYCLE_HSEL_LOW
  endfunction: get_beat_trans

  function void init_result();
    rdata = new[num_beats];
    resp  = new[num_beats];
  endfunction: init_result

endclass: ahb_transaction
