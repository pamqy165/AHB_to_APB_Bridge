/** Base sequence: helpers to send a single transfer / a burst on the AHB agent.
    Directed sequences turn off the distribution constraints of ahb_transaction,
    address / size / burst / idle cycles are fully decided by the sequence. */
class ahb_base_seq extends uvm_sequence #(ahb_transaction);
  `uvm_object_utils(ahb_base_seq)

  local string msg = "[BRIDGE_TB][AHB_BASE_SEQ]";

  function new(string name="ahb_base_seq");
    super.new(name);
  endfunction: new

  /** One transfer. a_wdata is aligned to the byte lane of a_addr (like a real master) */
  protected task do_single(addr_t a_addr, bit a_write, hsize_e a_size,
                           data_t a_wdata = '0, int unsigned a_idle = 0);
    ahb_transaction xact     = ahb_transaction::type_id::create("xact");
    data_t          lane_data = align_to_lane(a_size, a_addr, a_wdata);
    start_item(xact);
    xact.c_unmapped_dist.constraint_mode(0);
    xact.c_idle_dist.constraint_mode(0);
    if(!xact.randomize() with {
         addr        == a_addr;
         xact_type   == (a_write ? ahb_transaction::WRITE : ahb_transaction::READ);
         xfer_size   == a_size;
         burst_type  == HBURST_SINGLE;
         idle_cycles == a_idle;
         wdata[0]    == lane_data;
       })
      `uvm_fatal(msg,$sformatf("Randomize failed: addr=%08h",a_addr))
    finish_item(xact);
  endtask: do_single

  protected task do_write(addr_t a_addr, hsize_e a_size = HSIZE_WORD,
                          data_t a_wdata = '0, int unsigned a_idle = 0);
    do_single(a_addr, 1'b1, a_size, a_wdata, a_idle);
  endtask: do_write

  protected task do_write_rnd(addr_t a_addr, hsize_e a_size = HSIZE_WORD);
    do_single(a_addr, 1'b1, a_size, $urandom(), 0);
  endtask: do_write_rnd

  protected task do_read(addr_t a_addr, hsize_e a_size = HSIZE_WORD, int unsigned a_idle = 0);
    do_single(a_addr, 1'b0, a_size, '0, a_idle);
  endtask: do_read

  /** One burst, a_len is only used by INCR (undefined length) */
  protected task do_burst(addr_t a_addr, bit a_write, hsize_e a_size,
                          hburst_e a_burst, int unsigned a_len = 1);
    ahb_transaction xact = ahb_transaction::type_id::create("xact");
    start_item(xact);
    xact.c_unmapped_dist.constraint_mode(0);
    xact.c_idle_dist.constraint_mode(0);
    if(!xact.randomize() with {
         addr        == a_addr;
         xact_type   == (a_write ? ahb_transaction::WRITE : ahb_transaction::READ);
         xfer_size   == a_size;
         burst_type  == a_burst;
         (a_burst == HBURST_INCR) -> len == a_len;
         idle_cycles == 0;
       })
      `uvm_fatal(msg,$sformatf("Randomize failed: burst addr=%08h",a_addr))
    finish_item(xact);
  endtask: do_burst

endclass: ahb_base_seq
