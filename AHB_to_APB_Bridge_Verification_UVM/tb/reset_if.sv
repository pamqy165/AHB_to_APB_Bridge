`timescale 1ns / 1ps
interface reset_if (input logic HCLK);
  logic HRESETn;

  // Reset at the start of the simulation (5 clocks), as the testbench did before
  initial begin
    HRESETn = 1'b0;
    repeat(5) @(posedge HCLK);
    #1 HRESETn = 1'b1;
  end

  // Reset in the middle of a test. Call it right after a clock edge: the reset starts 1ns later
  task apply_reset(int unsigned cycles);
    #1 HRESETn = 1'b0;
    repeat(cycles) @(posedge HCLK);
    #1 HRESETn = 1'b1;
  endtask: apply_reset
endinterface: reset_if
