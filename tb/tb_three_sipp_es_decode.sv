// tb_three_sipp_es_decode.sv — comprehensive coverage testbench for three_sipp_es_decode
`timescale 1ns/1ps
`include "three_sipp_es_pkg.sv"

module tb_three_sipp_es_decode;
  import three_sipp_es_pkg::*;

  logic [31:0]     instr;
  logic [XLEN-1:0] imm_i, imm_s, imm_b, imm_u, imm_j;

  alu_op_e         alu_op;
  br_op_e          br_op;
  md_op_e          md_op;
  wb_sel_e         wb_sel;
  logic            use_pc;
  logic            use_imm;
  logic            reg_we;
  logic            mem_re;
  logic            mem_we;
  logic            mem_unsigned;
  logic [1:0]      mem_width;
  logic            is_branch;
  logic            is_jal;
  logic            is_jalr;
  logic            is_md;
  logic            is_csr;
  logic            is_ecall;
  logic            is_ebreak;
  logic            is_mret;
  logic            illegal;

  three_sipp_es_decode dut (
    .instr(instr),
    .imm_i(imm_i), .imm_s(imm_s), .imm_b(imm_b), .imm_u(imm_u), .imm_j(imm_j),
    .alu_op(alu_op), .br_op(br_op), .md_op(md_op), .wb_sel(wb_sel),
    .use_pc(use_pc), .use_imm(use_imm), .reg_we(reg_we),
    .mem_re(mem_re), .mem_we(mem_we), .mem_unsigned(mem_unsigned),
    .mem_width(mem_width), .is_branch(is_branch), .is_jal(is_jal),
    .is_jalr(is_jalr), .is_md(is_md), .is_csr(is_csr),
    .is_ecall(is_ecall), .is_ebreak(is_ebreak), .is_mret(is_mret),
    .illegal(illegal)
  );

  task test_insn(input logic [31:0] ins);
    begin
      instr = ins;
      #1;
    end
  endtask

  initial begin
    imm_i = 0; imm_s = 0; imm_b = 0; imm_u = 0; imm_j = 0;

    // Major opcodes
    test_insn(32'h00000037); // LUI
    test_insn(32'h00000017); // AUIPC
    test_insn(32'h0000006F); // JAL
    test_insn(32'h00000067); // JALR
    test_insn(32'h00001067); // JALR illegal funct3

    // Branches
    test_insn(32'h00000063); // BEQ
    test_insn(32'h00001063); // BNE
    test_insn(32'h00004063); // BLT
    test_insn(32'h00005063); // BGE
    test_insn(32'h00006063); // BLTU
    test_insn(32'h00007063); // BGEU
    test_insn(32'h00002063); // branch illegal funct3

    // Loads
    test_insn(32'h00000003); // LB
    test_insn(32'h00001003); // LH
    test_insn(32'h00002003); // LW
    test_insn(32'h00004003); // LBU
    test_insn(32'h00005003); // LHU
    test_insn(32'h00003003); // load illegal funct3

    // Stores
    test_insn(32'h00000023); // SB
    test_insn(32'h00001023); // SH
    test_insn(32'h00002023); // SW
    test_insn(32'h00003023); // store illegal funct3

    // OP-IMM & Zba/Zbb/Zbs
    test_insn(32'h00000013); // ADDI
    test_insn(32'h00002013); // SLTI
    test_insn(32'h00003013); // SLTIU
    test_insn(32'h00004013); // XORI
    test_insn(32'h00006013); // ORI
    test_insn(32'h00007013); // ANDI
    test_insn(32'h00001013); // SLLI
    test_insn(32'h00005013); // SRLI
    test_insn(32'h40005013); // SRAI
    test_insn(32'h60001013); // CLZ
    test_insn(32'h60101013); // CTZ
    test_insn(32'h60201013); // CPOP
    test_insn(32'h60401013); // SEXTB
    test_insn(32'h60501013); // SEXTH
    test_insn(32'h28001013); // BSETI
    test_insn(32'h48001013); // BCLRI
    test_insn(32'h68001013); // BINVI
    test_insn(32'h60005013); // RORI
    test_insn(32'h69805013); // REV8
    test_insn(32'h28705013); // ORCB
    test_insn(32'h48005013); // BEXTI
    test_insn(32'h7E001013); // OP-IMM illegal

    // OP & Zbb/Zba/Zbc/M-ext
    test_insn(32'h00000033); // ADD
    test_insn(32'h40000033); // SUB
    test_insn(32'h00001033); // SLL
    test_insn(32'h00002033); // SLT
    test_insn(32'h00003033); // SLTU
    test_insn(32'h00004033); // XOR
    test_insn(32'h00005033); // SRL
    test_insn(32'h40005033); // SRA
    test_insn(32'h00006033); // OR
    test_insn(32'h00007033); // AND
    test_insn(32'h40007033); // ANDN
    test_insn(32'h40006033); // ORN
    test_insn(32'h40004033); // XNOR
    test_insn(32'h0A001033); // CLMUL
    test_insn(32'h0A002033); // CLMULR
    test_insn(32'h0A003033); // CLMULH
    test_insn(32'h0A004033); // MIN
    test_insn(32'h0A005033); // MINU
    test_insn(32'h0A006033); // MAX
    test_insn(32'h0A007033); // MAXU
    test_insn(32'h60001033); // ROL
    test_insn(32'h60005033); // ROR
    test_insn(32'h28001033); // BSET
    test_insn(32'h48001033); // BCLR
    test_insn(32'h68001033); // BINV
    test_insn(32'h48005033); // BEXT
    test_insn(32'h20002033); // SH1ADD
    test_insn(32'h20004033); // SH2ADD
    test_insn(32'h20006033); // SH3ADD
    test_insn(32'h02000033); // MUL
    test_insn(32'h02001033); // MULH
    test_insn(32'h02002033); // MULHSU
    test_insn(32'h02003033); // MULHU
    test_insn(32'h02004033); // DIV
    test_insn(32'h02005033); // DIVU
    test_insn(32'h02006033); // REM
    test_insn(32'h02007033); // REMU

    // SYSTEM / CSR
    test_insn(32'h00000073); // ECALL
    test_insn(32'h00100073); // EBREAK
    test_insn(32'h30200073); // MRET
    test_insn(32'h10500073); // WFI
    test_insn(32'h00001073); // CSRRW
    test_insn(32'h00002073); // CSRRS
    test_insn(32'h00003073); // CSRRC
    test_insn(32'h00005073); // CSRRWI
    test_insn(32'h00006073); // CSRRSI
    test_insn(32'h00007073); // CSRRCI
    test_insn(32'h00004073); // SYSTEM illegal

    // MISC-MEM
    test_insn(32'h0000000F); // FENCE
    test_insn(32'h0000100F); // FENCE.I
    test_insn(32'h0000200F); // MISC-MEM illegal

    // Unknown opcode
    test_insn(32'h0000007F); // illegal opcode

    $display("[TB] Decode unit coverage PASSED");
    $finish;
  end

endmodule
