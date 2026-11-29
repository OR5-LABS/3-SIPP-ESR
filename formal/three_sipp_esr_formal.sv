// formal/three_sipp_esr_formal.sv — Formal SVA verification harness for 3-SIPP-ESR RV32IMC core
`timescale 1ns/1ps
`default_nettype none

module three_sipp_esr_formal (
  input wire clk,
  input wire rst
);
  import three_sipp_es_pkg::*;

  logic [31:0] imem_addr, imem_rdata;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  logic        dmem_re, dmem_we;
  logic [3:0]  dmem_be;
  logic        retire_valid;
  logic [31:0] retire_pc, retire_instr, retire_rd_val;
  logic        retire_rd_we;
  logic [4:0]  retire_rd;

  three_sipp_es_core #(
    .RESET_PC(32'h0000_0000)
  ) dut (
    .clk          (clk),
    .rst          (rst),
    .imem_addr    (imem_addr),
    .imem_rdata   (imem_rdata),
    .dmem_addr    (dmem_addr),
    .dmem_re      (dmem_re),
    .dmem_we      (dmem_we),
    .dmem_be      (dmem_be),
    .dmem_wdata   (dmem_wdata),
    .dmem_rdata   (dmem_rdata),
    .irq_timer    (1'b0),
    .irq_soft     (1'b0),
    .irq_ext      (1'b0),
    .retire_valid (retire_valid),
    .retire_pc    (retire_pc),
    .retire_instr (retire_instr),
    .retire_rd_we (retire_rd_we),
    .retire_rd    (retire_rd),
    .retire_rd_val(retire_rd_val),
    .dbg_haltreq  (1'b0),
    .dbg_resumereq(1'b0),
    .dbg_halted   (),
    .dbg_ar_valid (1'b0),
    .dbg_ar_write (1'b0),
    .dbg_ar_csr   (1'b0),
    .dbg_ar_regno (12'd0),
    .dbg_ar_wdata (32'd0),
    .dbg_ar_rdata (),
    .dbg_ar_done  ()
  );

  always @(posedge clk) begin
    if (!rst) begin
      // PC halfword aligned
      assert (imem_addr[0] == 1'b0);
      // Register x0 invariant
      if (retire_valid && retire_rd_we && (retire_rd == 5'd0)) begin
        assert (retire_rd_val == 32'd0);
      end
    end
  end

endmodule
`default_nettype wire
