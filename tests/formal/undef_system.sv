// Inserted into three_sipp_es_core by undef_system.sh. Proven by induction: an instruction that only resembles
// ECALL, EBREAK, xRET, WFI, a CSR instruction, FENCE or FENCE.I ends in an illegal-instruction trap.
  logic fv_rst = 1'b1;                  // the first cycle is a reset
  always_ff @(posedge clk) fv_rst <= 1'b0;
  always_comb if (fv_rst) assume (rst);
  // F: the bit that travels with the instruction is the check of its own fields.
  always_comb if (!fv_rst && !rst && fx_valid)
    A_bit: assert (fx_sys_ok == ((fx_len == 3'd2) || sys_fields_ok(fx_instr)));
  // supporting fact: C.EBREAK is the only compressed instruction with one of the two opcodes
  always_comb if (!fv_rst && !rst && fx_valid)
    A_comp: assert ((fx_len == 3'd4) || (fx_len == 3'd2 && fx_instr[6:0] != 7'h0f && (fx_instr[6:0] != 7'h73 || fx_instr == 32'h00100073)));
  // X: written again from the instruction listings of the two manuals, not from the decoder.
  wire fv_sys  = (fx_instr[6:0] == 7'h73), fv_misc = (fx_instr[6:0] == 7'h0f);
  wire fv_def  = (fx_instr == 32'h00000073) || (fx_instr == 32'h00100073) || (fx_instr == 32'h30200073) || (fx_instr == 32'h10500073) ||
                 (SECURE && USER_TRAPS && fx_instr == 32'h00200073);              // ECALL EBREAK MRET WFI, URET
  wire fv_undef = fv_sys ? (fx_instr[13:12] == 2'b00 && !fv_def) : (fv_misc && fx_instr[14:12] > 3'd1);
  wire fv_now   = ex_v && !ex_freeze && !irq_now && !dbg_mode;                     // X decides about this instruction now
  always_comb if (!fv_rst && !rst && fv_now && fv_undef && !acc_fetch_fault && !trig_x_hit) begin
    A_trap:  assert (ex_trap && ex_cause == 4'd2 && ex_tval == ((fx_len == 3'd2) ? 32'd0 : fx_instr));
    A_quiet: assert (!x_go && !x_go_early && !to_debug_now && !dmem_we && !csr_we_x);
  end
  // and the defined ones are not trapped by this check
  always_comb if (!fv_rst && !rst && ex_v && fv_def) A_def: assert (!illegal_eff);
  always_comb if (!fv_rst && !rst && ex_v && fv_misc && fx_instr[14:12] < 3'd2) A_fence: assert (!illegal_eff);
`ifdef FV_COVER
  always_comb if (!fv_rst && !rst && fv_now && !acc_fetch_fault) begin
    C_ecall:  cover (fx_instr == 32'h000000f3 && ex_trap);
    C_ebreak: cover (fx_instr == 32'h00108073 && ex_trap && dcsr_ebreakm);
    C_mret:   cover (fx_instr == 32'h302000f3 && ex_trap && cur_priv == 2'b11);
    C_f4:     cover (fx_instr[14:12] == 3'd4 && fv_sys && ex_trap);
    C_cbo:    cover (fx_instr == 32'h0000a00f && ex_trap);
    C_def:    cover (fx_instr == 32'h30200073 && x_go);
    C_cebreak: cover (fx_len == 3'd2 && fx_instr == 32'h00100073 && ex_trap && ex_cause == 4'd3);
  end
`endif
