// ============================================================================
//  combo.sv  -  Combination-lock FSM  (UBC CPEN 211, Lab 6 "combo" module)
// ----------------------------------------------------------------------------
//  Drives a hotel-safe style lock from a 4x4 keypad. A 6-digit code is entered
//  then committed with '#'. The first committed code programs the secret and
//  LOCKS the safe; entering the same code again UNLOCKS it; '*' cancels a
//  partial entry. The seven-segment displays show "_OPEn_" / "LOCHED" when
//  idle, or the password incrementally as it is typed.
//
//  Inputs key_code/key_validn come from a separate keyboard FPGA over GPIO, so
//  they are asynchronous to this clock. Per the lab's reliability rules the
//  design synchronizes key_validn through two flops, then samples key_code one
//  cycle after the validn edge (the kc1/kc2 pipeline keeps the data aligned).
//
//  Single-board self-test: drive key_code on SW[3:0] and pulse key_validn with
//  KEY[1] (see combo_selftest_top.sv).
//
//  key_code encoding: 0x0-0x9 = digits, 0xE = '#' (commit), 0xF = '*' (clear).
//  Note: resetn here is sampled active-HIGH (reset taken while resetn == 1).
// ============================================================================
module combo #(
  parameter int DIGITS = 6
)(
  input  logic       clk,
  input  logic       resetn,
  input  logic [3:0] key_code,
  input  logic       key_validn,
  output logic [6:0] HEX5, HEX4, HEX3, HEX2, HEX1, HEX0,
  output logic [9:0] LEDR
);

  localparam int W = DIGITS * 4;

  localparam logic [3:0] K_STAR = 4'hF, K_HASH = 4'hE;

  // Two-flop synchronizer on the valid strobe (v1,v2) plus an extra delay pair
  // (d1,d2) used to make a single-cycle press pulse; key_code is delayed to
  // match (kc1,kc2) so the digit is stable when sampled.
  logic v1, v2, d1, d2;
  logic [3:0] kc1, kc2;

  always_ff @(posedge clk) begin
    v1  <= ~key_validn;
    v2  <= v1;
    d1  <= v2;
    d2  <= d1;
    kc1 <= key_code;
    kc2 <= kc1;
  end

  // One pulse per press: rising edge of the synchronized valid signal.
  logic sample_now;
  assign sample_now = d1 & ~d2;

  typedef enum logic [0:0] {S_SHOW = 1'b0, S_ENTER = 1'b1} st_t;
  st_t s, ns;

  logic locked;
  logic [W-1:0] secret, entry;
  logic [$clog2(DIGITS+1)-1:0] countn;

  always_ff @(posedge clk) begin
    if (resetn) begin
      s      <= S_SHOW;
      locked <= 1'b0;
      secret <= '0;
      entry  <= '0;
      countn <= '0;
    end else begin
      s <= ns;
      if (s == S_SHOW) begin
        // Idle: a non-control key starts a fresh entry (counts as digit 1).
        entry  <= '0;
        countn <= '0;
        if (sample_now && kc2 != K_STAR && kc2 != K_HASH) begin
          entry  <= {entry[W-5:0], kc2};
          countn <= 1;
        end
      end else begin
        if (sample_now) begin
          if (kc2 == K_STAR) begin
            // '*' cancels the in-progress entry.
            entry  <= '0;
            countn <= '0;
          end else if (kc2 == K_HASH) begin
            // '#' commits, but only a full DIGITS-long entry does anything.
            if (countn == DIGITS) begin
              if (!locked) begin
                secret <= entry;   // first commit programs the secret + locks
                locked <= 1'b1;
              end else begin
                if (entry == secret) locked <= 1'b0;  // correct code unlocks
                else                 locked <= 1'b1;   // wrong code stays locked
              end
            end
            entry  <= '0;
            countn <= '0;
          end else if (countn < DIGITS) begin
            // Shift the new digit in (most recent on HEX0), cap at DIGITS.
            entry  <= {entry[W-5:0], kc2};
            countn <= countn + 1;
          end
        end
      end
    end
  end

  // Debug LEDs: last key code, the sample pulse, and the synced valid level.
  assign LEDR[3:0] = kc2;
  assign LEDR[8]   = sample_now;
  assign LEDR[9]   = v2;
  assign LEDR[7:4] = 4'b0;

  ///FSM next state
  always_comb begin
    ns = s;
    case (s)
      S_SHOW:  if (sample_now && kc2 != K_STAR && kc2 != K_HASH) ns = S_ENTER;
      S_ENTER: if (sample_now && kc2 == K_HASH) ns = S_SHOW;
    endcase
  end

  // Seven-segment fonts (active-low: 0 = segment lit).
  localparam logic [6:0] H[0:15] = '{
    7'b1000000, 7'b1111001, 7'b0100100, 7'b0110000,
    7'b0011001, 7'b0010010, 7'b0000010, 7'b1111000,
    7'b0000000, 7'b0010000, 7'b0001000, 7'b0000011,
    7'b1000110, 7'b0100001, 7'b0000110, 7'b0001110
  };

  // Letter glyphs for status words (K approximated by H -> "LOCHED").
  localparam logic [6:0]
    O = 7'b1000000, P = 7'b0001100, E = 7'b0000110, N = 7'b0101011,
    L = 7'b1000111, C = 7'b1000110, Hh = 7'b0001001, D = 7'b0100001, B = 7'b1111111;

  logic [3:0] n0,n1,n2,n3,n4,n5;
  assign n0 = entry[ 3: 0];
  assign n1 = entry[ 7: 4];
  assign n2 = entry[11: 8];
  assign n3 = entry[15:12];
  assign n4 = entry[19:16];
  assign n5 = entry[23:20];

  // display logic
  always_comb begin
    if (s == S_ENTER && countn != '0) begin
      HEX0 = (countn >= 1) ? H[n0] : B;
      HEX1 = (countn >= 2) ? H[n1] : B;
      HEX2 = (countn >= 3) ? H[n2] : B;
      HEX3 = (countn >= 4) ? H[n3] : B;
      HEX4 = (countn >= 5) ? H[n4] : B;
      HEX5 = (countn >= 6) ? H[n5] : B;
    end else begin
      if (!locked) begin
        HEX5=O; HEX4=P; HEX3=E; HEX2=N; HEX1=B; HEX0=B;
      end else begin
        HEX5=L; HEX4=O; HEX3=C; HEX2=Hh; HEX1=E; HEX0=D;
      end
    end
  end

endmodule
