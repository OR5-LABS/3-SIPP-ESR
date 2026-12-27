// An interrupt replaces the instruction in X. Proven here: after that, no second interrupt is taken before an
// instruction retires (normally or as a trap). So interrupts cannot keep the core from making progress, and a
// gap between two retirements holds at most one replaced instruction.
// Any program, any memory contents, any interrupt lines. Assumed: no debugger, and software arms no debug trigger.
module irq_once (input wire clk, rst, input wire [31:0] imem_rdata, dmem_rdata, input wire [2:0] irq);
  three_sipp_es_core #(
`ifdef COMPACT_CFG
    `THREE_SIPP_ES_COMPACT_PARAMS,
`elsif SECURE_CFG
    .SECURE(1'b1),
`endif
    .BHT_BITS(2), .GHR_BITS(2)) c (.clk, .rst, .imem_addr(), .imem_en(), .imem_rdata, .dmem_addr(), .dmem_re(), .dmem_we(), .dmem_be(), .dmem_wdata(), .dmem_rdata,
    .irq_timer(irq[0]), .irq_soft(irq[1]), .irq_ext(irq[2]), .retire_valid(), .retire_pc(), .retire_instr(), .retire_rd_we(), .retire_rd(), .retire_rd_val(),
    .dbg_haltreq(1'b0), .dbg_resumereq(1'b0), .dbg_halted(), .dbg_ar_valid(1'b0), .dbg_ar_write(1'b0), .dbg_ar_csr(1'b0), .dbg_ar_regno(12'd0), .dbg_ar_wdata(32'd0),
    .dbg_ar_rdata(), .dbg_ar_done());
  reg past = 1'b0; reg [2:0] age = 3'd0;       // cycles since the interrupt was taken; 0: an instruction has left X since then
  always @(posedge clk) begin
    past <= 1'b1; assume (rst == !past);
    if (rst) age <= 3'd0; else if (c.take_irq) age <= 3'd1; else if (c.x_commit && !c.mem_beat_stall) age <= 3'd0; else if (age != 0 && age != 3'd7) age <= age + 3'd1;
    if (past && !rst) begin
      A_once: assert (!(age != 0 && c.take_irq));
      // needed by the induction
`ifndef COMPACT_CFG
      assume (!(c.csr_we_eff && c.csr_waddr == 12'h7A1));
      I_trg: assert (c.tdata1_cfg[0][27:0] == 28'd0 && c.tdata1_cfg[1][27:0] == 28'd0);
`ifndef SECURE_CFG
      I_m: assert (c.u_csr.priv == 2'b11);
`endif
`endif
      I_dbg: assert (!c.dbg_mode && !c.step_active && !c.halt_req && !c.dcsr_ebreakm && !c.dcsr_step);
      if (age != 0) I_w: assert (!c.xw_valid || age <= 3'd1);
      I_rec: assert (c.tq_m || age != 3'd1);
      if (age == 3'd1 || age == 3'd2) I_empty: assert (!c.ex_v);
      if (age >= 3'd2) I_off: assert (c.u_csr.priv == 2'b11 && !c.u_csr.mstatus[3] && !c.tq_m && !c.tq_mret && !c.csr_we_eff);
      if (age >= 3'd3) I_req: assert (!c.irq_q);
      V_div: cover (c.take_irq && c.x_is_div);
      V_long: cover (age == 3'd7);
    end
  end
endmodule
