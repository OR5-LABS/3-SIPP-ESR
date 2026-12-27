// ============================================================================
// three_sipp_esr_branch.sv — conditional-branch comparator (shared leaf cell).
// Given a decoded branch op and the two (already-forwarded) operands, decides
// whether the branch is taken. Purely combinational.
// ============================================================================
`include "three_sipp_esr_pkg.sv"

module three_sipp_es_branch
  import three_sipp_es_pkg::*;
#(
  parameter bit SMALL = 1'b0   // one shared magnitude comparator
)(
  input  br_op_e          br_op,
  input  logic [XLEN-1:0] a,
  input  logic [XLEN-1:0] b,
  output logic            taken
);
  generate if (SMALL) begin : g_small
    wire sgn = (br_op == BR_LT) || (br_op == BR_GE);
    wire lt  = {a[XLEN-1] ^ sgn, a[XLEN-2:0]} < {b[XLEN-1] ^ sgn, b[XLEN-2:0]};
    wire eq  = (a == b);
    always_comb unique case (br_op)
      BR_EQ :         taken = eq;
      BR_NE :         taken = !eq;
      BR_LT, BR_LTU:  taken = lt;
      BR_GE, BR_GEU:  taken = !lt;
      default:        taken = 1'b0;
    endcase
  end else begin : g_full
    always_comb unique case (br_op)
      BR_EQ : taken = (a == b);
      BR_NE : taken = (a != b);
      BR_LT : taken = ($signed(a) <  $signed(b));
      BR_GE : taken = ($signed(a) >= $signed(b));
      BR_LTU: taken = (a <  b);
      BR_GEU: taken = (a >= b);
      default: taken = 1'b0;
    endcase
  end endgenerate
endmodule
