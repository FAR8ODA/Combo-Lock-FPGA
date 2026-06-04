// ============================================================================
//  combo_selftest_top.sv  -  DE1-SoC board wrapper for the combo lock
// ----------------------------------------------------------------------------
//  Single-board self-test harness (no second keyboard FPGA required):
//    SW[3:0]  -> key_code   (the digit / '#' / '*' to feed in)
//    KEY[1]   -> manual keypress (active-low button)
//    KEY[0]   -> reset
//  KEY[1] is synchronized through two flops and edge-detected here, then turned
//  into the active-low key_validn pulse the combo core expects. The lower LEDs
//  echo the core's debug signals; LEDR[7:4] mirror SW[3:0] for visual feedback.
// ============================================================================
module combo_selftest_top(
  input  logic        CLOCK_50,
  input  logic [9:0]  SW,
  input  logic [3:0]  KEY,
  output logic [6:0]  HEX5,HEX4,HEX3,HEX2,HEX1,HEX0,
  output logic [9:0]  LEDR
);
  logic key1_sync0, key1_sync1, key1_prev;
  always_ff @(posedge CLOCK_50) begin
    key1_sync0 <= KEY[1];
    key1_sync1 <= key1_sync0;
    key1_prev  <= key1_sync1;
  end

  logic press_pulse;
  assign press_pulse = (key1_prev == 1'b1) && (key1_sync1 == 1'b0);
  logic key_validn_pulse;
  assign key_validn_pulse = ~press_pulse;

  logic [9:0] ledr_int;
  combo u (
    .clk        (CLOCK_50),
    .resetn     (KEY[0]),
    .key_code   (SW[3:0]),
    .key_validn (key_validn_pulse),
    .HEX5       (HEX5),
    .HEX4       (HEX4),
    .HEX3       (HEX3),
    .HEX2       (HEX2),
    .HEX1       (HEX1),
    .HEX0       (HEX0),
    .LEDR       (ledr_int)
  );

  assign LEDR[3:0] = ledr_int[3:0];
  assign LEDR[8]   = ledr_int[8];
  assign LEDR[9]   = ledr_int[9];
  assign LEDR[7:4] = SW[3:0];
endmodule
