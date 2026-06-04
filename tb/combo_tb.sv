// ============================================================================
//  combo_tb.sv  -  Self-checking testbench for the combination lock
// ----------------------------------------------------------------------------
//  Exercises the FSM end to end and checks results automatically:
//    1. after reset the lock is OPEN
//    2. the first 6-digit '#' submission programs the secret and LOCKS
//    3. a wrong code keeps it LOCKED
//    4. '*' clears a partial entry
//    5. the correct code UNLOCKS
//    6. a too-short submission is ignored
//
//  Exit status is non-zero if any check fails, so CI goes red on a regression.
//  Run:  iverilog -g2012 -o sim combo.sv combo_tb.sv && vvp sim
// ============================================================================
`timescale 1ns/1ps

module combo_tb;
  localparam int DIGITS = 6;

  logic        clk = 1'b0;
  logic        resetn;
  logic [3:0]  key_code;
  logic        key_validn;
  logic [6:0]  HEX5, HEX4, HEX3, HEX2, HEX1, HEX0;
  logic [9:0]  LEDR;

  localparam logic [3:0] STAR = 4'hF, HASH = 4'hE;

  integer tests  = 0;
  integer errors = 0;

  always #5 clk = ~clk;

  combo #(.DIGITS(DIGITS)) dut (
    .clk(clk), .resetn(resetn),
    .key_code(key_code), .key_validn(key_validn),
    .HEX5(HEX5), .HEX4(HEX4), .HEX3(HEX3),
    .HEX2(HEX2), .HEX1(HEX1), .HEX0(HEX0),
    .LEDR(LEDR)
  );

  task automatic check(input logic cond, input string msg);
    begin
      tests = tests + 1;
      if (cond) $display("  [PASS] %s", msg);
      else begin errors = errors + 1; $display("  [FAIL] %s", msg); end
    end
  endtask

  // Synchronous, active-high reset pulse.
  task automatic do_reset;
    begin
      resetn = 1'b1; repeat (4) @(negedge clk);
      resetn = 1'b0; repeat (2) @(negedge clk);
    end
  endtask

  // One debounced key press: hold code, pulse active-low strobe, let it settle.
  task automatic press(input logic [3:0] code);
    begin
      key_code = code;
      @(negedge clk);
      key_validn = 1'b0; repeat (4) @(negedge clk);
      key_validn = 1'b1; repeat (6) @(negedge clk);
    end
  endtask

  task automatic enter_123456;
    begin
      press(4'h1); press(4'h2); press(4'h3);
      press(4'h4); press(4'h5); press(4'h6);
    end
  endtask

  initial begin
    $dumpfile("combo.vcd");
    $dumpvars(0, combo_tb);

    key_code = 4'h0; key_validn = 1'b1; resetn = 1'b1;
    $display("== combo lock self-checking testbench ==");

    do_reset;
    check(dut.locked === 1'b0, "after reset: unlocked");
    check(dut.s      === 1'b0, "after reset: in SHOW state");

    enter_123456;
    check(dut.countn === DIGITS, "six digits registered");
    press(HASH);
    check(dut.locked === 1'b1,       "locked after first submit");
    check(dut.secret === 24'h123456, "secret stored as 0x123456");
    check(dut.s      === 1'b0,       "returned to SHOW after submit");

    press(4'h6); press(4'h5); press(4'h4);
    press(4'h3); press(4'h2); press(4'h1);
    press(HASH);
    check(dut.locked === 1'b1, "stays locked after wrong code");

    press(4'h1); press(4'h2);
    check(dut.countn === 3'd2, "two digits before clear");
    press(STAR);
    check(dut.countn === 3'd0 && dut.entry === 24'h0, "'*' cleared entry");

    enter_123456;
    press(HASH);
    check(dut.locked === 1'b0, "unlocked with correct code");

    press(4'h1); press(4'h2); press(4'h3);
    press(HASH);
    check(dut.locked === 1'b0, "short (<6) submit ignored");

    $display("------------------------------------------");
    if (errors == 0) begin
      $display("ALL %0d CHECKS PASSED", tests);
      $finish;
    end else begin
      $display("%0d of %0d CHECKS FAILED", errors, tests);
      $fatal(1, "testbench failed");
    end
  end

  initial begin
    #500000;
    $display("[FAIL] timeout");
    $fatal(1, "timeout");
  end
endmodule
