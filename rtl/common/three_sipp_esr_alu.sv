// ============================================================================
// three_sipp_esr_alu.sv — Combinational RV32I + Zba/Zbb/Zbs/Zicond ALU.
//
// One adder/subtractor (also SLT and shNadd), one right shifter (left shifts and
// rotates run through it bit-reversed) and one logic unit, selected by an AND-OR
// multiplexer. MIN/MAX, CLZ/CTZ/CPOP and CLMUL* are in three_sipp_esr_bitmanip.sv.
// The units are controlled by instruction bits and always compute; the decoded
// operation arrives later and only selects the result.
// ZB=0 leaves the RV32I operations only.
// ============================================================================
`include "three_sipp_esr_pkg.sv"

module three_sipp_es_alu
  import three_sipp_es_pkg::*;
#(
  parameter bit ZB = 1'b1
)(
  input  alu_op_e          op,       // selects the result
  input  logic [31:0]      instr,    // OP, OP-IMM, LUI or AUIPC: sets up the units
  input  logic [XLEN-1:0]  a,
  input  logic [XLEN-1:0]  b,
  output logic [XLEN-1:0]  y
);
  function automatic [31:0] rev(input [31:0] v);
    for (int i = 0; i < 32; i++) rev[i] = v[31-i];
  endfunction

  wire [2:0] f3    = instr[14:12];
  wire       is_op = instr[5];                      // register-register form
  wire       upper = instr[2];                      // LUI, AUIPC

  // ---- adder ---------------------------------------------------------------
  wire shn   = ZB && is_op && instr[29] && !upper;          // SH1ADD / SH2ADD / SH3ADD
  wire sub   = !upper && !shn && ((f3 != 3'b000) || (is_op && instr[30]));   // SUB, SLT, SLTU
  wire [31:0] add_a = !shn ? a : (f3[2:1] == 2'b01) ? {a[30:0], 1'b0} :
                                 (f3[2:1] == 2'b10) ? {a[29:0], 2'b0} : {a[28:0], 3'b0};
  wire [32:0] sum   = {1'b0, add_a} + {1'b0, b ^ {32{sub}}} + {32'd0, sub};
  wire        lt    = (!f3[0] && (a[31] ^ b[31])) ? a[31] : !sum[32];

  // ---- shifter (SLL, SRL, SRA, ROL, ROR) -----------------------------------
  wire [4:0]  sh    = b[4:0];
  wire        rot   = ZB && instr[29];
  wire        left  = !f3[2];
  wire [31:0] shin  = left ? rev(a) : a;
  wire [31:0] shhi  = rot ? shin : {32{instr[30] & f3[2] & a[31]}};
  wire [63:0] shw   = {shhi, shin} >> sh;
  wire [31:0] shr   = shw[31:0];
  wire [31:0] shout = left ? rev(shr) : shr;

  // ---- logic (AND, OR, XOR, with inverted operand B for ANDN, ORN, XNOR) ----
  wire        binv  = ZB && is_op && instr[30];
  wire [31:0] bl    = b ^ {32{binv}};
  wire [31:0] lgc   = (f3[1:0] == 2'b00) ? (a ^ bl) : (f3[1:0] == 2'b10) ? (a | bl) : (a & bl);

  logic [31:0] misc;
  generate if (ZB) begin : g_zb
    wire [31:0] bitm = 32'd1 << sh;
    always_comb unique case (op)
      ALU_SEXTB:  misc = {{24{a[7]}},  a[7:0]};
      ALU_SEXTH:  misc = {{16{a[15]}}, a[15:0]};
      ALU_ZEXTH:  misc = {16'd0, a[15:0]};
      ALU_REV8:   misc = {a[7:0], a[15:8], a[23:16], a[31:24]};
      ALU_ORCB:   misc = {{8{|a[31:24]}}, {8{|a[23:16]}}, {8{|a[15:8]}}, {8{|a[7:0]}}};
      ALU_BSET:   misc = a |  bitm;
      ALU_BCLR:   misc = a & ~bitm;
      ALU_BINV:   misc = a ^  bitm;
      ALU_BEXT:   misc = {31'd0, a[sh]};
      ALU_CZEQZ:  misc = (b == 32'd0) ? 32'd0 : a;
      ALU_CZNEZ:  misc = (b != 32'd0) ? 32'd0 : a;
      default:    misc = 32'd0;
    endcase
  end else begin : g_nozb
    assign misc = 32'd0;
  end endgenerate

  wire s_add = (op == ALU_ADD) || (op == ALU_SUB) ||
               (ZB && ((op == ALU_SH1ADD) || (op == ALU_SH2ADD) || (op == ALU_SH3ADD)));
  wire s_sh  = (op == ALU_SLL) || (op == ALU_SRL) || (op == ALU_SRA) ||
               (ZB && ((op == ALU_ROL) || (op == ALU_ROR)));
  wire s_slt = (op == ALU_SLT) || (op == ALU_SLTU);
  wire s_lgc = (op == ALU_AND) || (op == ALU_OR) || (op == ALU_XOR) ||
               (ZB && ((op == ALU_ANDN) || (op == ALU_ORN) || (op == ALU_XNOR)));
  wire s_b   = (op == ALU_PASS_B);
  assign y = ({32{s_add}} & sum[31:0]) | ({32{s_sh}} & shout) | {31'd0, s_slt & lt} |
             ({32{s_lgc}} & lgc) | ({32{s_b}} & b) | misc;
endmodule
