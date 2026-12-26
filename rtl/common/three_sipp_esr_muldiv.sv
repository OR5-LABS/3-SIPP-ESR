// ============================================================================
// three_sipp_esr_muldiv.sv — RV32M divide/remainder unit (multi-cycle).
//
// Multiplication is pipelined in the core (DSP blocks), not here.
//   FAST=1 : restoring division on magnitudes, two quotient bits per cycle. The dividend
//            is first aligned to the divisor, so only the quotient bits that can be
//            non-zero are computed; a sign fix-up cycle is added only when needed.
//   FAST=0 : one quotient bit per cycle, starting at the dividend's top set bit. Smaller.
// Both give the RISC-V results for division by zero and overflow.
//
// Handshake: pulse `start` for one cycle with op/a/b valid. `busy` stays high
// while computing; `done` pulses for one cycle when `result` is valid.
// ============================================================================
`include "three_sipp_esr_pkg.sv"

module three_sipp_es_muldiv
  import three_sipp_es_pkg::*;
#(
  parameter bit FAST = 1'b1
)(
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
  generate if (FAST) begin : g_fast
  typedef enum logic [1:0] { S_IDLE, S_NORM, S_DIV, S_FIN } state_e;
  state_e state;

  logic            want_rem, neg_q, div_by_zero, div_overflow;
  logic [XLEN-1:0] a_q, dd, dv;            // raw dividend; |dividend|; |divisor|
  logic [XLEN-1:0] rem, rest, quot;        // partial remainder (< divisor), dividend bits left
  logic [5:0]      cnt;                    // quotient bits still to compute
  logic            done_q;
  logic [XLEN-1:0] result_q;

  assign busy   = (state != S_IDLE);
  assign done   = done_q;
  assign result = result_q;

  wire is_signed = (op == MD_DIV) || (op == MD_REM);

  // ---- alignment (S_NORM) ---------------------------------------------------
  function automatic logic [4:0] msb(input logic [XLEN-1:0] v);
    msb = 5'd0;
    for (int i = 1; i < 32; i++) if (v[i]) msb = 5'(i);
  endfunction
  wire [5:0]  k     = {1'b0, msb(dd)} - {1'b0, msb(dv)};   // k[5]: quotient is certainly 0
  wire [63:0] align = {32'b0, dd} << (5'd31 - k[4:0]);     // remainder starts at |dividend| >> (k+1)

  // ---- two restoring steps ---------------------------------------------------
  wire [XLEN:0]   s1 = {rem, rest[31]};
  wire [XLEN:0]   d1 = s1 - {1'b0, dv};
  wire [XLEN-1:0] r1 = d1[XLEN] ? s1[XLEN-1:0] : d1[XLEN-1:0];
  wire [XLEN:0]   s2 = {r1, rest[30]};
  wire [XLEN:0]   d2 = s2 - {1'b0, dv};
  wire [XLEN-1:0] r2 = d2[XLEN] ? s2[XLEN-1:0] : d2[XLEN-1:0];
  wire            one    = (cnt == 6'd1);
  wire [XLEN-1:0] rem_n  = one ? r1 : r2;
  wire [XLEN-1:0] quot_n = one ? {quot[30:0], ~d1[XLEN]} : {quot[29:0], ~d1[XLEN], ~d2[XLEN]};
  wire            last   = (cnt <= 6'd2);

  always_ff @(posedge clk) begin
    if (rst) begin
      state    <= S_IDLE;
      done_q   <= 1'b0;
      result_q <= '0;
    end else begin
      done_q <= 1'b0;
      unique case (state)
        S_IDLE: if (start) begin
          want_rem     <= (op == MD_REM) || (op == MD_REMU);
          neg_q        <= (op == MD_DIV) ? (a[31] ^ b[31]) : ((op == MD_REM) && a[31]);
          div_by_zero  <= (b == 32'd0);
          div_overflow <= is_signed && (a == 32'h8000_0000) && (b == 32'hFFFF_FFFF);
          a_q          <= a;
          dd           <= (is_signed && a[31]) ? (~a + 1'b1) : a;
          dv           <= (is_signed && b[31]) ? (~b + 1'b1) : b;
          state        <= S_NORM;
        end

        S_NORM: begin
          rem  <= align[63:32];
          rest <= align[31:0];
          quot <= '0;
          cnt  <= {1'b0, k[4:0]} + 6'd1;
          if (div_by_zero || div_overflow || k[5]) begin
            // x/0 = -1, x%0 = x; overflow: -2^31/-1 = -2^31, remainder 0; |a| < |b|: 0 and a
            result_q <= div_by_zero  ? (want_rem ? a_q : 32'hFFFF_FFFF)
                      : div_overflow ? (want_rem ? 32'd0 : 32'h8000_0000)
                      :                (want_rem ? a_q : 32'd0);
            done_q <= 1'b1;
            state  <= S_IDLE;
          end else state <= S_DIV;
        end

        S_DIV: begin
          rem  <= rem_n;
          quot <= quot_n;
          rest <= rest << 2;
          cnt  <= cnt - 6'd2;
          if (last) begin
            result_q <= want_rem ? rem_n : quot_n;
            done_q   <= !neg_q;
            state    <= neg_q ? S_FIN : S_IDLE;
          end
        end

        S_FIN: begin
          result_q <= ~result_q + 1'b1;
          done_q   <= 1'b1;
          state    <= S_IDLE;
        end
      endcase
    end
  end
  end else begin : g_small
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

  logic done_q; logic [XLEN-1:0] result_q;
  assign busy = (state != S_IDLE); assign done = done_q; assign result = result_q;

  always_ff @(posedge clk) begin
    done_q <= 1'b0;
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
        result_q <= want_rem ? (neg_rem  ? (~rem + 1'b1)      : rem)
                           : (neg_quot ? (~quotient + 1'b1) : quotient);
        done_q <= 1'b1;
        state  <= S_IDLE;
      end
    endcase
    if (rst) begin state <= S_IDLE; done_q <= 1'b0; end
  end
  end endgenerate
endmodule
