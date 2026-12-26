// ============================================================================
// three_sipp_esr_muldiv.sv — RV32M divide/remainder unit (multi-cycle).
//
// Iterative shift-subtract over magnitudes, one quotient bit per cycle, starting
// at the dividend's top set bit (the bits above it are always 0), plus a sign
// fix-up cycle: 4 to 35 cycles. RISC-V results for division by zero and overflow
// fall out of the algorithm (zero) or of the magnitudes (overflow).
// Multiplication is pipelined in the core (DSP blocks), not here.
//
// Handshake: pulse `start` for one cycle with op/a/b valid. `busy` stays high
// while computing; `done` pulses for one cycle when `result` is valid.
// ============================================================================
`include "three_sipp_esr_pkg.sv"

module three_sipp_es_muldiv
  import three_sipp_es_pkg::*;
(
  input  logic              clk,
  input  logic              rst,
  input  logic              start,
  input  md_op_e            op,        // MD_DIV, MD_DIVU, MD_REM or MD_REMU
  input  logic [XLEN-1:0]   a,
  input  logic [XLEN-1:0]   b,
  output logic              busy,
  output logic              done,
  output logic [XLEN-1:0]   result
);
  typedef enum logic [1:0] { S_IDLE, S_NORM, S_DIV, S_FIN } state_e;
  state_e state;

  logic            want_rem, neg_quot, neg_rem;
  logic [4:0]      bit_idx;                       // current dividend bit (31 .. 0)
  logic [XLEN-1:0] dividend, divisor, quotient, rem;

  wire             is_signed = (op == MD_DIV) || (op == MD_REM);
  wire [XLEN:0]    rem_shifted = {rem, dividend[bit_idx]};
  wire [XLEN+1:0]  diff        = {1'b0, rem_shifted} - {2'b00, divisor};
  wire             fits        = !diff[XLEN+1];

  logic [4:0] msb;
  always_comb begin
    msb = 5'd0;
    for (int i = 1; i < 32; i++) if (dividend[i]) msb = 5'(i);
  end

  assign busy = (state != S_IDLE);

  always_ff @(posedge clk) begin
    done <= 1'b0;
    case (state)
      S_IDLE: if (start) begin
        want_rem <= (op == MD_REM) || (op == MD_REMU);
        dividend <= (is_signed && a[31]) ? (~a + 1'b1) : a;
        divisor  <= (is_signed && b[31]) ? (~b + 1'b1) : b;
        neg_quot <= is_signed && (a[31] ^ b[31]) && (b != 32'd0);
        neg_rem  <= is_signed && a[31];
        // x / 0 = all ones: the subtraction always fits, but bits skipped by the
        // early start would stay 0, so preset them.
        quotient <= (b == 32'd0) ? '1 : '0;
        rem      <= '0;
        state    <= S_NORM;
      end
      S_NORM: begin
        bit_idx <= msb;
        state   <= S_DIV;
      end
      S_DIV: begin
        rem      <= fits ? diff[XLEN-1:0] : rem_shifted[XLEN-1:0];
        quotient <= {quotient[XLEN-2:0], fits};
        bit_idx  <= bit_idx - 1'b1;
        if (bit_idx == 5'd0) state <= S_FIN;
      end
      S_FIN: begin
        result <= want_rem ? (neg_rem  ? (~rem + 1'b1)      : rem)
                           : (neg_quot ? (~quotient + 1'b1) : quotient);
        done   <= 1'b1;
        state  <= S_IDLE;
      end
    endcase
    if (rst) begin state <= S_IDLE; done <= 1'b0; end
  end
endmodule
