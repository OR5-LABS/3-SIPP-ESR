// PMP access faults with SECURE=1, inserted into three_sipp_es_core by pmp_access.sh. The rules
// are written again from the privileged specification (first matching entry decides; no match:
// M-mode only; an unlocked entry does not bind M-mode), without using three_sipp_esr_pmp.sv,
// and compared with what the core does, for any program, any rules, any interrupts, triggers and
// debugger actions:
//   A  an access fault is reported only if the rules deny the access, with the right cause
//   B  a denied access always traps; a denied fetch always with cause 1
//   C  no data-bus access is made for a denied fetch, load, store or atomic, in any beat
//   D  an instruction that traps writes no register and makes no memory access later
//   E  a denied fetch changes no CSR and does not execute MRET
// "The rules" are those in force when the instruction leaves X. Assumed: mseccfg stays 0.
  function automatic logic fv_allowed(input logic [29:0] a, input logic m_mode, input logic r, w, x);
    logic hit, found, run; logic [7:0] c; logic [31:0] top, bot, care;
    found = 1'b0; fv_allowed = m_mode;
    for (int i = 0; i < NPMP; i++) begin
      c = pmpcfg_w[8*i +: 8]; top = pmpaddr_w[32*i +: 32]; bot = (i == 0) ? 32'd0 : pmpaddr_w[32*((i == 0) ? 0 : i-1) +: 32];
      run = 1'b1; for (int k = 0; k < 32; k++) begin care[k] = !run; if (!top[k]) run = 1'b0; end
      case (c[4:3])
        2'b00: hit = 1'b0;
        2'b01: hit = ({2'b00, a} >= bot) && ({2'b00, a} < top);
        2'b10: hit = ({2'b00, a} == top);
        default: hit = ((({2'b00, a} ^ top) & care) == 32'd0);
      endcase
      if (hit && !found) begin
        found = 1'b1;
        fv_allowed = (m_mode && !c[7]) || ((!r || c[0]) && (!w || c[1]) && (!x || c[2]));
      end
    end
  endfunction
  wire         fv_im   = (cur_priv == 2'b11);
  wire         fv_dm   = u_csr.mstatus[17] ? (u_csr.mstatus[12:11] == 2'b11) : fv_im;     // MPRV
  wire [31:0]  fv_pc   = {fx_pc[31:1], 1'b0};
  wire [31:0]  fv_pce  = fv_pc + ((fx_len == 3'd2) ? 32'd1 : 32'd3);
  wire [1:0]   fv_w    = is_amo ? 2'd2 : d_mem_width;
  wire [31:0]  fv_lae  = ls_addr + (fv_w == 2'd2 ? 32'd3 : fv_w == 2'd1 ? 32'd1 : 32'd0);
  wire         fv_f1   = fv_allowed(fv_pc[31:2], fv_im, 0, 0, 1);
  wire         fv_d1   = fv_allowed(ls_addr[31:2], fv_dm, ls_re, ls_we, 0);
  wire         fv_fden = ex_v && !(fv_f1 && fv_allowed(fv_pce[31:2], fv_im, 0, 0, 1));
  wire         fv_dden = ex_v && (ls_re || ls_we) && !(fv_d1 && fv_allowed(fv_lae[31:2], fv_dm, ls_re, ls_we, 0));
  wire         fv_go   = x_commit && !mem_beat_stall;                                      // leaves X now
  logic        fv_past = 1'b0, fv_mok, fv_mst; logic [31:0] fv_ma, fv_me;
  always_ff @(posedge clk) begin
    fv_past <= 1'b1;
    if (!mem_beat_stall) begin
      fv_mok <= fv_go && (ls_re || ls_we) && !fv_fden && !fv_dden && !ex_trap; fv_mst <= ls_we;
      fv_ma <= ls_addr; fv_me <= fv_lae;
    end
  end
  always_comb begin
    if (!fv_past) assume (rst);
    assume (u_csr.mseccfg == 3'd0);
    if (fv_past && !rst) begin
      // supporting facts for the induction
      if (dbg_mode) assert (!fx_valid && !xw_valid && !rdr_q);
      assert (mbeat <= 2'd2);
      if (fx_valid) assert (fx_len == 3'd2 || fx_len == 3'd4);
      if (xw_valid && (xw_mem_re || xw_mem_we || xw_is_amo)) begin
        assert (fv_mok && xw_result == fv_ma && (xw_mem_we ? fv_mst : 1'b1));
        assert (xw_addr_lo == fv_ma[1:0]);
        assert (!(xw_is_amo && (xw_mem_re || xw_mem_we)));
        assert (fv_me == fv_ma + ((xw_is_amo || xw_mem_width == 2'd2) ? 32'd3 : xw_mem_width == 2'd1 ? 32'd1 : 32'd0));
        if (xw_is_amo && xw_is_amo_rmw) assert (fv_mst);
      end
      if (g_pmp.pmp_b2 && ex_v) begin
        assert (g_pmp.ls_span || g_pmp.if_span);
        assert (!csr_we_eff && !tq_m && !tq_mret);
        assert (g_pmp.ff_q == !fv_f1);
        if (ls_re || ls_we) assert (g_pmp.df_q == !fv_d1);      // (without an access the address means nothing)
        if (ls_re || ls_we) assert (g_pmp.ls_span_q == g_pmp.ls_span);
        if (ls_re || ls_we) assert (g_pmp.ls_next == (g_pmp.ls_span ? ls_addr[31:2] + 30'd1 : ls_addr[31:2]));
        assert (g_pmp.if_next == (g_pmp.if_span ? fx_pc[31:2] + 30'd1 : fx_pc[31:2]));
      end
      if (tq_m || tq_mret) assert (rdr_q);
      // forwarding decided at fetch agrees with the instruction now in W
      if (ex_v && xw_valid && xw_reg_we) begin
        assert (fx_h1 == (xw_rd == rs1 && xw_rd != 5'd0));
        assert (fx_h2 == (xw_rd == rs2 && xw_rd != 5'd0));
      end
      if (g_pmp.pmp_b2 && ex_v) assert (!use_stall && !mem_beat_stall && !csr_wait);
      if (g_pmp.pmp_b2) assert (fx_valid && !rdr_q);
      // the properties
      if (fv_go && ex_trap && ex_cause == 4'd1) A_fetch: assert (fv_fden);
      if (fv_go && ex_trap && ex_cause == 4'd5) A_load:  assert (fv_dden && !ls_we);
      if (fv_go && ex_trap && ex_cause == 4'd7) A_store: assert (fv_dden && ls_we);
      if (fv_go && fv_fden)                     B_fetch: assert (ex_trap && ex_cause == 4'd1);
      if (fv_go && fv_dden)                     B_data:  assert (ex_trap);
      if (!mem_beat_stall && (fv_fden || fv_dden)) C_deny: assert (!dmem_re && !dmem_we);
      if ((dmem_re || dmem_we) && !mem_beat_stall) C_first: assert (ex_v && fv_allowed(dmem_addr[31:2], fv_dm, dmem_re, dmem_we, 0));
      if ((dmem_re || dmem_we) && mem_beat_stall)  C_later: assert (fv_mok && (dmem_addr[31:2] == fv_ma[31:2] || dmem_addr[31:2] == fv_me[31:2]) && (!dmem_we || fv_mst));
      if (fv_fden) E_csr: assert (!csr_we_x && !(d_is_mret && x_go_early) && !(is_uret && x_go_early));
    end
  end
  // E again, at the registers that drive the CSR file one cycle later
  logic fv_fq; always_ff @(posedge clk) fv_fq <= fv_fden && !rst;
  always_comb if (fv_past && !rst && fv_fq) E_port: assert (!csr_we_eff && !tq_mret && !u_csr.mret && !u_csr.csr_we);
  // D: the X/W register of a trapping instruction
  logic fv_xt; always_ff @(posedge clk) if (!mem_beat_stall) fv_xt <= fv_go && ex_trap;
  always_comb if (fv_past && !rst && xw_valid && fv_xt) D_none: assert (!xw_reg_we && !xw_mem_re && !xw_mem_we && !xw_is_amo);
`ifdef FV_COVER
  always_comb if (fv_past && !rst) begin
    V_fetch:  cover (fv_go && ex_trap && ex_cause == 4'd1);
    V_store:  cover (fv_go && ex_trap && ex_cause == 4'd7);
    V_span_f: cover (fv_go && ex_trap && ex_cause == 4'd1 && fv_f1);
    V_span_d: cover (fv_go && ex_trap && ex_cause == 4'd5 && fv_d1);
    V_user:   cover (dmem_re && !fv_im);
    V_span_ok: cover (fv_go && !ex_trap && g_pmp.pmp_b2 && !fv_im);
  end
`endif
