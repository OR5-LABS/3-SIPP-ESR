// Verification top: 3-SIPP-ESR with its memory ports, interrupts and RVFI trace exposed.
// The memory and devices are modelled in vtop.cpp.
// Copy over verif/tb/cores/three_sipp_esr.sv of the 5-SIPP-ESR repository. That version ties
// imem_en to 1, which is right only for RTL before commit 2d6acdb (no imem_en port).
`include "three_sipp_esr_compact.svh"
module vtop #(
  parameter bit          SECURE   = 1'b0,   // ignored with -DTHREE_SIPP_ES_COMPACT
  parameter logic [31:0] RESET_PC = 32'h8000_0000
)(
  input  wire        clk, rst,
  output wire [31:0] imem_addr, output wire imem_en, input wire [31:0] imem_rdata,
  output wire [31:0] dmem_addr, output wire dmem_re, dmem_we, output wire [3:0] dmem_be,
  output wire [31:0] dmem_wdata, input wire [31:0] dmem_rdata,
  input  wire        irq_timer, irq_soft, irq_ext,
  output wire        rvfi_valid, rvfi_trap, rvfi_intr,
  output wire [31:0] rvfi_insn, rvfi_pc_rdata, rvfi_pc_wdata, rvfi_rd_wdata,
  output wire [4:0]  rvfi_rd_addr, output wire [1:0] rvfi_mode,
  output wire [31:0] rvfi_mem_addr, rvfi_mem_wdata, rvfi_mem_rdata,
  output wire [3:0]  rvfi_mem_rmask, rvfi_mem_wmask
);
`ifdef THREE_SIPP_ES_COMPACT
  three_sipp_es_core #(`THREE_SIPP_ES_COMPACT_PARAMS, .RESET_PC(RESET_PC)) u_core (
`else
  three_sipp_es_core #(.SECURE(SECURE), .RESET_PC(RESET_PC)) u_core (
`endif
    .clk, .rst, .imem_addr, .imem_en, .imem_rdata, .dmem_addr, .dmem_re, .dmem_we, .dmem_be,
    .dmem_wdata, .dmem_rdata, .irq_timer, .irq_soft, .irq_ext,
    .retire_valid(), .retire_pc(), .retire_instr(), .retire_rd_we(), .retire_rd(), .retire_rd_val(),
    .dbg_haltreq(1'b0), .dbg_resumereq(1'b0), .dbg_halted(), .dbg_ar_valid(1'b0), .dbg_ar_write(1'b0),
    .dbg_ar_csr(1'b0), .dbg_ar_regno(12'd0), .dbg_ar_wdata(32'd0), .dbg_ar_rdata(), .dbg_ar_done(),
    .rvfi_valid, .rvfi_order(), .rvfi_insn, .rvfi_trap, .rvfi_halt(), .rvfi_intr, .rvfi_mode, .rvfi_ixl(),
    .rvfi_rs1_addr(), .rvfi_rs2_addr(), .rvfi_rs1_rdata(), .rvfi_rs2_rdata(), .rvfi_rd_addr, .rvfi_rd_wdata,
    .rvfi_pc_rdata, .rvfi_pc_wdata, .rvfi_mem_addr, .rvfi_mem_rmask, .rvfi_mem_wmask,
    .rvfi_mem_rdata, .rvfi_mem_wdata);
endmodule
