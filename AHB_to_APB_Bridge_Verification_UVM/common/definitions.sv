`ifndef DEFINITIONS_SV
`define DEFINITIONS_SV

package definitions_pkg;

  // --------------------------------------------------------------------------
  // Thong so he thong 
  // --------------------------------------------------------------------------
  parameter int ADDR_WIDTH  = 32;
  parameter int DATA_WIDTH  = 32;
  parameter int STRB_WIDTH  = DATA_WIDTH/8;
  parameter int NUM_SLAVES  = 4;
  parameter int SLAVE_ABITS = 12;   // Moi slave 4KB
  parameter int SLAVE_ASIZE  = 1 << SLAVE_ABITS;

  // Base address cua 4 APB slave
  parameter bit [ADDR_WIDTH-1:0] SLAVE_ABASE [NUM_SLAVES] = '{
    32'h8000_0000,  // Slave 0
    32'h8000_1000,  // Slave 1
    32'h8000_2000,  // Slave 2
    32'h8000_3000   // Slave 3
  };

  // Timeout
  parameter int TIMEOUT_CYCLES = 1000;

  // --------------------------------------------------------------------------
  // Kieu du lieu
  // --------------------------------------------------------------------------
  typedef bit [ADDR_WIDTH-1:0] addr_t;
  typedef bit [DATA_WIDTH-1:0] data_t;
  typedef bit [STRB_WIDTH-1:0] strb_t;

  // HTRANS
  typedef enum bit [1:0] {
    HTRANS_IDLE   = 2'b00,
    HTRANS_BUSY   = 2'b01,
    HTRANS_NONSEQ = 2'b10,
    HTRANS_SEQ    = 2'b11
  } htrans_e;

  // HSIZE 
  typedef enum bit [2:0] {
    HSIZE_BYTE = 3'b000,
    HSIZE_HALF = 3'b001,
    HSIZE_WORD = 3'b010
  } hsize_e;

  // HBURST
  typedef enum bit [2:0] {
    HBURST_SINGLE = 3'b000,
    HBURST_INCR   = 3'b001,
    HBURST_WRAP4  = 3'b010,
    HBURST_INCR4  = 3'b011,
    HBURST_WRAP8  = 3'b100,
    HBURST_INCR8  = 3'b101,
    HBURST_WRAP16 = 3'b110,
    HBURST_INCR16 = 3'b111
  } hburst_e;

  // HRESP
  typedef enum bit {
    HRESP_OKAY  = 1'b0,
    HRESP_ERROR = 1'b1
  } hresp_e;

  // --------------------------------------------------------------------------
  // Ham giai ma ADDRESS
  // --------------------------------------------------------------------------
  function automatic int get_slave_idx(input addr_t addr);
    addr_t base;
    for (int idx = 0; idx < NUM_SLAVES; idx++) begin
      base = SLAVE_ABASE[idx];
      if (addr[ADDR_WIDTH-1:SLAVE_ABITS] === base[ADDR_WIDTH-1:SLAVE_ABITS])
        return idx;
    end
    return -1; // No slave
  endfunction

  function automatic bit is_mapped(input addr_t addr);
    return (get_slave_idx(addr) >= 0);
  endfunction

  function automatic bit [SLAVE_ABITS-1:0] calc_paddr(input addr_t addr);
    return addr[SLAVE_ABITS-1:0];
  endfunction

  // --------------------------------------------------------------------------
  // Ham PPROT = {~HPROT[0], 1'b1, HPROT[1]}
  // --------------------------------------------------------------------------
  function automatic bit [2:0] calc_pprot(input bit [3:0] hprot);
    return {~hprot[0], 1'b1, hprot[1]};
  endfunction

  // --------------------------------------------------------------------------
  // Ham PSTRB
  // --------------------------------------------------------------------------
  function automatic strb_t calc_pstrb(input bit [2:0] hsize, input addr_t addr);
    case (hsize)
      HSIZE_WORD: return 4'b1111;
      HSIZE_HALF: return addr[1] ? 4'b1100 : 4'b0011;
      HSIZE_BYTE: begin
        case (addr[1:0])
          2'b00:   return 4'b0001;
          2'b01:   return 4'b0010;
          2'b10:   return 4'b0100;
          2'b11:   return 4'b1000;
          default: return 4'b0000;
        endcase
      end
      default: return 4'b0000;
    endcase
  endfunction

  function automatic data_t strb_to_mask(input strb_t strb);
    data_t data_mask = '0;
    for (int byte_idx = 0; byte_idx < STRB_WIDTH; byte_idx++)
      if (strb[byte_idx]) data_mask[8*byte_idx +: 8] = 8'hFF;
    return data_mask;
  endfunction

  function automatic data_t calc_lane_mask(input bit [2:0] hsize, input addr_t addr);
    return strb_to_mask(calc_pstrb(hsize, addr));
  endfunction

  // --------------------------------------------------------------------------
  // Ham align du lieu theo lane
  // --------------------------------------------------------------------------
  function automatic data_t align_to_lane(input bit [2:0] hsize, 
                                          input addr_t addr, 
                                          input data_t data);
    case (hsize)
      HSIZE_HALF: return addr[1] ? {data[15:0], 16'h0} : {16'h0, data[15:0]};
      HSIZE_BYTE: return {24'h0, data[7:0]} << {addr[1:0], 3'b000};
      HSIZE_WORD: return data;
      default:    return data;
    endcase
  endfunction

  // --------------------------------------------------------------------------
  // Tinh so beat cua AHB burst
  // --------------------------------------------------------------------------
  function automatic int get_burst_length(input bit [2:0] hburst);
    case (hburst)
      HBURST_SINGLE:                 return 1;
      HBURST_WRAP4,  HBURST_INCR4:   return 4;
      HBURST_WRAP8,  HBURST_INCR8:   return 8;
      HBURST_WRAP16, HBURST_INCR16:  return 16;
      default:                       return 0;
    endcase
  endfunction

  // Kiem tra burst co wrap hay khong
  function automatic bit is_wrap(input bit [2:0] hburst);
    return (hburst == HBURST_WRAP4 || hburst == HBURST_WRAP8 || hburst == HBURST_WRAP16);
  endfunction

  // --------------------------------------------------------------------------
  // Tinh dia chi của beat tiep theo trong AHB burst
  // --------------------------------------------------------------------------
  function automatic addr_t calc_beat_addr (input addr_t start_addr, 
                                            input bit [2:0] hsize,
                                            input bit [2:0] hburst, 
                                            input int beat_idx); 
    int unsigned bytes_per_beat  = 1 << hsize;  // So byte moi beat: 1, 2, 4 byte
    int unsigned wrap_size;
    addr_t wrap_base, wrap_offset;
    if (is_wrap(hburst)) begin
      wrap_size = bytes_per_beat * get_burst_length(hburst);
      wrap_base = start_addr & ~(addr_t'(wrap_size) - 1);
      wrap_offset = (start_addr - wrap_base + beat_idx * bytes_per_beat ) % wrap_size;
      return wrap_base + wrap_offset;
    end
    return start_addr + beat_idx * bytes_per_beat ;
  endfunction

endpackage : definitions_pkg

`endif
