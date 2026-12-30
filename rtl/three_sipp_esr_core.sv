// ============================================================================
// three_sipp_esr_core.sv — RV32IMACB_Zcb, 3-stage in-order pipeline (F | X | W).
//
//   F : fetched word on imem_rdata -> decompress; next fetch address
//   X : decode + register read + execute + load/store address phase
//   W : load data / product -> register write
//
// Memory interface: SYNCHRONOUS READ (block RAM, SRAM macro). imem_addr is the
// address of the NEXT fetch and imem_rdata returns it one clock later; dmem_* is
// driven from X and dmem_rdata is sampled in W. Nothing uses the falling clock
// edge, so every path has a full period.
//
// Hazards: results held in the X/W register are forwarded to X. A load, atomic or
// multiply followed immediately by a user of its result stalls X for one cycle
// (the value is then read from the register file).
// Control flow is predicted in F and checked in X; the redirect is applied from a
// register, so a misprediction or trap costs 2 bubbles.
//
// Reuses the verified family leaf cells (ALU/muldiv/CSR/regfile).
// ============================================================================
`include "three_sipp_esr_pkg.sv"

module three_sipp_es_core
  import three_sipp_es_pkg::*;
#(
  parameter logic [XLEN-1:0] RESET_PC = 32'h0000_0000,
  // SECURE=1 adds User privilege mode and an 8-region PMP with Smepmp.
  // SECURE=0 is M-mode only and elaborates none of that logic.
  parameter bit              SECURE    = 1'b0,
  // Dynamic branch prediction (gshare BHT + BTB), ON by default. Halfword-granular
  // (pc[1] in the index) so RVC 4-byte branches at 2-byte-aligned PCs can't alias a
  // neighbouring compressed instr into a false BTB hit. BPRED=0 = static predict-
  // not-taken. Same design/verification path as three_sipp_es_core (see its comment).
  parameter bit              BPRED     = 1,
  parameter int unsigned     BHT_BITS  = 8,   // 2^8 = 256 2-bit gshare counters
  parameter int unsigned     BTB_BITS  = 7,   // 2^7 = 128 direct-mapped BTB entries
  parameter int unsigned     GHR_BITS  = 4,   // global history length
  // 1: a load/AMO/multiply result is used one cycle later (short clock path)
  // 0: it is forwarded straight into X (no stall, but memory -> ALU in one cycle)
  parameter bit              LOAD_STALL = 1'b1,
  // Options that a small configuration can leave out
  parameter bit              ZB        = 1'b1,  // Zba, Zbb, Zbc, Zbs, Zicond
  parameter bit              DEBUG     = 1'b1,  // external debug (halt, step, abstract access)
  parameter bit              TRIGGERS  = 1'b1,  // two mcontrol6 triggers
  parameter bit              HPM       = 1'b1,  // mhpmcounter3..6
  parameter int              NPMP      = 8,     // PMP entries with SECURE (0..8)
  parameter bit              FAST_DIV  = 1'b1,  // 1: 2 quotient bits per cycle, 0: 1 bit, smaller
  // user-level traps with SECURE (medeleg, uret, u* CSRs: the withdrawn N extension)
  parameter bit              USER_TRAPS = 1'b0,
  // Area options (the defaults are the full-size core)
  parameter int unsigned     BTB_TGTW  = 31,    // stored target bits [BTB_TGTW:1]; the bits above come from the PC
  parameter int unsigned     BTB_TAGW  = 11,    // partial tag width (2..)
  parameter bit              SMALL     = 1'b0   // same behaviour from fewer LUTs, longer paths
)(
  input  logic              clk,
  input  logic              rst,
  output logic [XLEN-1:0]   imem_addr,
  output logic              imem_en,      // read enable; imem_rdata must hold while 0
  input  logic [XLEN-1:0]   imem_rdata,
  output logic [XLEN-1:0]   dmem_addr,
  output logic              dmem_re,
  output logic              dmem_we,
  output logic [3:0]        dmem_be,
  output logic [XLEN-1:0]   dmem_wdata,
  input  logic [XLEN-1:0]   dmem_rdata,
  input  logic              irq_timer,    // CLINT/PLIC pending lines (tie 0 if unused)
  input  logic              irq_soft,
  input  logic              irq_ext,
  output logic              retire_valid,
  output logic [XLEN-1:0]   retire_pc,
  output logic [XLEN-1:0]   retire_instr,
  output logic              retire_rd_we,
  output logic [4:0]        retire_rd,
  output logic [XLEN-1:0]   retire_rd_val,
  // ---- RISC-V external debug (tie haltreq / ar_valid = 0 if no DM) ---------
  input  logic              dbg_haltreq,
  input  logic              dbg_resumereq,
  output logic              dbg_halted,
  input  logic              dbg_ar_valid,
  input  logic              dbg_ar_write,
  input  logic              dbg_ar_csr,
  input  logic [11:0]       dbg_ar_regno,
  input  logic [XLEN-1:0]   dbg_ar_wdata,
  output logic [XLEN-1:0]   dbg_ar_rdata,
  output logic              dbg_ar_done
`ifdef RISCV_FORMAL
  ,
  // RISC-V Formal Interface (riscv-formal). Sampled when rvfi_valid=1.
  output logic              rvfi_valid,
  output logic [63:0]       rvfi_order,
  output logic [31:0]       rvfi_insn,
  output logic              rvfi_trap,
  output logic              rvfi_halt,
  output logic              rvfi_intr,
  output logic [1:0]        rvfi_mode,
  output logic [1:0]        rvfi_ixl,
  output logic [4:0]        rvfi_rs1_addr,
  output logic [4:0]        rvfi_rs2_addr,
  output logic [XLEN-1:0]   rvfi_rs1_rdata,
  output logic [XLEN-1:0]   rvfi_rs2_rdata,
  output logic [4:0]        rvfi_rd_addr,
  output logic [XLEN-1:0]   rvfi_rd_wdata,
  output logic [XLEN-1:0]   rvfi_pc_rdata,
  output logic [XLEN-1:0]   rvfi_pc_wdata,
  output logic [XLEN-1:0]   rvfi_mem_addr,
  output logic [3:0]        rvfi_mem_rmask,
  output logic [3:0]        rvfi_mem_wmask,
  output logic [XLEN-1:0]   rvfi_mem_rdata,
  output logic [XLEN-1:0]   rvfi_mem_wdata
`endif
);
  // ---- pipeline registers --------------------------------------------------
  // F/X
  logic [XLEN-1:0] fx_pc, fx_instr;
  logic            fx_valid;
  logic [2:0]      fx_len;          // bytes of the FX instruction (2 or 4)
  logic [1:0]      fx_ctr;          // BHT counter read with the instruction
  logic            fx_h1, fx_h2;    // rs1/rs2 is the rd of the instruction one ahead (now in W)
  logic            fx_sys_ok;       // the fields of a SYSTEM instruction are valid (sys_fields_ok)
  logic            straddle;        // mid 2-beat fetch of a word-straddling 32b instr
  logic [15:0]     strad_lo;        // low half captured in beat 1
  // branch-prediction bits carried F -> X (describe the fetched instruction)
  logic                fx_pred_taken;   // predicted taken at F
  logic [XLEN-1:0]     fx_pred_target;  // predicted next-PC at F
  logic [GHR_BITS-1:0] fx_ghist;        // GHR snapshot at fetch
  // X/W
  logic [XLEN-1:0] xw_pc, xw_instr, xw_result, xw_store_data;
  logic [4:0]      xw_rd;
  logic            xw_valid, xw_reg_we, xw_mem_re, xw_mem_we;
  logic [1:0]      xw_mem_width, xw_addr_lo;
  logic            xw_mem_unsigned;
  logic [3:0]      xw_be;
  logic            xw_is_amo, xw_is_lr, xw_is_sc, xw_is_amo_rmw;
  logic [4:0]      xw_amo_f5;
  logic            xw_sc_ok, xw_is_mul, xw_mul_hi, xw_is_late;
  alu_op_e         xw_alu_op;
  logic [XLEN-1:0] xw_opa;           // operand A of the late unit

  logic            redirect;
  logic [XLEN-1:0] redirect_target;  // of mret/uret, jumps, branches, FENCE.I
  logic            rdr_q;            // redirect, applied one cycle after X decided it
  logic [XLEN-1:0] rdr_ctl_q;        // redirect_target, registered
  logic            rdr_trap_q, rdr_dbg_q;
  wire  [XLEN-1:0] rdr_tgt_q;        // where to fetch from when rdr_q is set
  wire             ex_v = fx_valid && !rdr_q;   // X holds a right-path instruction
  wire             x_stall;          // X waits: load-use, divide or second PMP lookup
  wire             mem_beat_stall;   // W needs the data bus for another beat
  logic [1:0]      mbeat;            // beat of a multi-beat access in W
  logic [31:0]     ld_w0;            // first word of a misaligned load / AMO old value
  wire             fe_stall  = x_stall | mem_beat_stall;
  wire             ex_freeze = fe_stall;   // no X side effects while X waits

  // ---- RISC-V external debug (drain-to-halt on this 3-stage pipeline) -------
  logic            dbg_mode;        // halted in debug mode
  logic            halt_req;        // halt requested; fetch frozen, pipe draining
  logic            step_active;     // resumed with step; halt after one fetch
  logic [XLEN-1:0] dpc, dscratch0;
  logic            dcsr_ebreakm, dcsr_step;
  logic [2:0]      dcsr_cause;
  logic            dbg_ar_busy;
  logic            dpc_cap_valid;   // dpc captured from an ebreak (its own PC)
  logic [XLEN-1:0] dpc_cap;
  assign dbg_halted = dbg_mode;
  wire dbg_hreq = DEBUG && dbg_haltreq;
  wire dbg_arv  = DEBUG && dbg_ar_valid;
  // EBREAK enters debug (not a trap) when dcsr.ebreakm is set
  wire acc_fetch_fault;              // PMP fetch fault (assigned in X)
  wire irq_now;                      // X holds the first instruction that must not run any more (assigned in X)
  wire ebreak_to_debug = ex_v && !ex_freeze && !irq_now && (fx_instr==32'h00100073) && dcsr_ebreakm && !dbg_mode && !acc_fetch_fault;
  wire trig_to_debug;                // trigger with action=1 (assigned in X)
  wire to_debug_now = ebreak_to_debug | trig_to_debug;
  logic dbg_trig_cause;              // halt cause: 1 = trigger, 0 = ebreak
  // freeze the front-end (no new fetch) while halting/halted/step-1-done/ebreak
  wire step_halt_now = step_active && fx_valid && !dbg_mode;
  wire dbg_freeze = dbg_mode | halt_req | (dbg_hreq & ~dbg_mode) |
                    step_halt_now;   // (to_debug_now flushes through rdr_q, then halt_req holds)
  wire dbg_resume_now = dbg_mode & dbg_resumereq;
  wire pipe_drained = !fx_valid && !xw_valid && !rdr_q;   // nothing left in X or W
  // debug abstract-access (borrow idle regfile/CSR ports while halted)
  wire        dbg_do     = dbg_mode && dbg_arv && !dbg_ar_busy;
  wire        dbg_gpr_we = dbg_do && dbg_ar_write && !dbg_ar_csr;
  wire        dbg_csr_local = (dbg_ar_regno==12'h7b0)||(dbg_ar_regno==12'h7b1)||(dbg_ar_regno==12'h7b2);
  wire        dbg_csr_we = dbg_do && dbg_ar_write && dbg_ar_csr && !dbg_csr_local;
  wire [XLEN-1:0] dcsr_val = {4'd4, 12'd0, dcsr_ebreakm, 6'd0,
                              dcsr_cause, 3'd0, dcsr_step, 2'b11};

  // ==========================================================================
  // F stage
  // ==========================================================================
  // The next fetch address depends only on registers (PC, BTB, BHT, RAS) and on two
  // "is it compressed" bit pairs of the fetched word. A BTB hit steers the fetch
  // with no bubble; X checks every prediction.
  localparam int unsigned BHT_ENTRIES = (1 << BHT_BITS);
  localparam int unsigned BTB_ENTRIES = (1 << BTB_BITS);
  // Partial tags and targets: a wrong hit or target only costs a misprediction (X checks
  // every prediction, also on instructions that are not jumps).
  // Word address folded with pc[1]: 4-byte code uses every entry, and compressed
  // code at a 2-byte boundary still gets its own index. pc[1] is part of the tag.
  function automatic logic [BTB_BITS-1:0] btb_idx(input logic [XLEN-1:0] a);
    btb_idx = a[BTB_BITS+1:2] ^ {a[1], {(BTB_BITS-1){1'b0}}};
  endfunction
  function automatic logic [BTB_TAGW-1:0] btb_tagf(input logic [XLEN-1:0] a);
    btb_tagf = {a[BTB_BITS+BTB_TAGW:BTB_BITS+2], a[1]};
  endfunction
  localparam logic [1:0] BT_BRANCH = 2'd0, BT_JUMP = 2'd1, BT_RET = 2'd2, BT_NONE = 2'd3;

  (* ram_style = "distributed" *) logic [1:0]          bht [0:BHT_ENTRIES-1];
  logic [BTB_ENTRIES-1:0]                              btb_valid;
  (* ram_style = "distributed" *) logic [BTB_TAGW-1:0] btb_tag [0:BTB_ENTRIES-1];
  (* ram_style = "distributed" *) logic [BTB_TGTW:1]   btb_tgt [0:BTB_ENTRIES-1];
  (* ram_style = "distributed" *) logic [1:0]          btb_typ [0:BTB_ENTRIES-1];
  logic [GHR_BITS-1:0]  ghist;

  logic [XLEN-1:0]      pc;        // PC of the instruction whose word is on imem_rdata
  logic [XLEN-1:2]      faddr;     // word address that produced imem_rdata

  // Halfword-granular indexing (pc[1] included): with RVC, a branch can sit on a
  // 2-byte boundary next to a non-branch in the same word.
  wire [BHT_BITS-1:0] bht_rd_idx = pc[BHT_BITS:1] ^ BHT_BITS'(ghist);
  wire [BTB_BITS-1:0] btb_rd_idx = btb_idx(pc);
  wire [1:0]          bht_rd     = bht[bht_rd_idx];
  wire [1:0]          btb_rd_typ = btb_typ[btb_rd_idx];
  // SMALL: no valid bits, an unused entry has type BT_NONE (which never predicts)
  wire                btb_hit    = BPRED && (SMALL || btb_valid[btb_rd_idx]) &&
                                   (btb_tag[btb_rd_idx] == btb_tagf(pc));

  // predictor-update signals (registered in X, consumed by the update block)
  logic                bp_upd_en, bp_upd_cond, bp_upd_taken, bp_upd_ret;
  logic [XLEN-1:0]     bp_upd_pc, bp_upd_target;
  logic [GHR_BITS-1:0] bp_upd_ghist;
  logic [1:0]          bp_upd_ctr;

  // ---- Return address stack: pushed/popped by right-path instructions in X ---
  localparam int unsigned RAS_N = 8, RAS_PW = 3;
  logic [XLEN-1:1]   ras [0:RAS_N-1];
  logic [RAS_PW-1:0] ras_ptr;      // next free slot
  logic [RAS_PW:0]   ras_cnt;
  logic [XLEN-1:1]   ras_top;      // registered copy of the top entry
  logic              ras_valid;

  wire             if_pred_taken  = btb_hit && ((btb_rd_typ == BT_JUMP) ||
                                                (btb_rd_typ == BT_RET && ras_valid) ||
                                                (btb_rd_typ == BT_BRANCH && bht_rd[1]));
  wire [XLEN-1:1]  btb_rd_tgt;
  generate if (BTB_TGTW < XLEN-1) begin : g_shorttgt
    assign btb_rd_tgt = {pc[XLEN-1:BTB_TGTW+1], btb_tgt[btb_rd_idx]};
  end else begin : g_fulltgt
    assign btb_rd_tgt = btb_tgt[btb_rd_idx];
  end endgenerate
  wire [XLEN-1:0]  if_pred_target = {(btb_rd_typ == BT_RET) ? ras_top : btb_rd_tgt, 1'b0};

  // ---- fetched word -> instruction -------------------------------------------
  wire [15:0] fetch_half = pc[1] ? imem_rdata[31:16] : imem_rdata[15:0];
  wire [31:0] c_instr32;
  wire        c_is_comp, c_illegal;
  three_sipp_es_rvc u_rvc (.instr16(fetch_half), .instr32(c_instr32),
                     .is_compressed(c_is_comp), .decomp_illegal(c_illegal));
  wire        lo_comp = (imem_rdata[1:0]   != 2'b11);
  wire        hi_comp = (imem_rdata[17:16] != 2'b11);
  // 32-bit instruction in the upper half whose low half is not saved yet
  wire        need_straddle = pc[1] && !straddle && !hi_comp;
  wire        is_comp_f     = !straddle && (pc[1] ? hi_comp : lo_comp);
  wire [31:0] fetched_instr = straddle  ? {imem_rdata[15:0], strad_lo}
                            : is_comp_f ? (c_illegal ? 32'h0 : c_instr32)
                            : imem_rdata;

  // Register numbers of the fetched instruction against the rd of the one in X, compared
  // for both forms before the length is known.
  wire [4:0]  x_rd_f = fx_instr[11:7];
  wire [31:0] raw32  = straddle ? {imem_rdata[15:0], strad_lo} : imem_rdata;
  wire        x_rd_nz = (x_rd_f != 5'd0);
  wire        w_h1 = x_rd_nz && (raw32[19:15] == x_rd_f);
  wire        w_h2 = x_rd_nz && (raw32[24:20] == x_rd_f);
  wire        c_h1 = x_rd_nz && (c_instr32[19:15] == x_rd_f) && !c_illegal;
  wire        c_h2 = x_rd_nz && (c_instr32[24:20] == x_rd_f) && !c_illegal;

  // ---- CSR address check, decided while the instruction is being fetched --------
  // An access to a CSR this core does not have is an illegal instruction. Registers the
  // privileged spec requires but which have no function here read 0 (mstatush, mimpid,
  // mconfigptr, mhpmcounter/mhpmevent 7..31; with U-mode mcounteren, menvcfg, mseccfgh).
  // dcsr/dpc/dscratch exist in Debug Mode only, which does not execute instructions.
  function automatic logic csr_exists(input logic [11:0] a);
    casez (a)      // first match wins (the ranges below include some of these)
      12'h300, 12'h301, 12'h304, 12'h305, 12'h310,                       // mstatus misa mie mtvec mstatush
      12'h340, 12'h341, 12'h342, 12'h343, 12'h344,                       // mscratch mepc mcause mtval mip
      12'hB00, 12'hB02, 12'hB80, 12'hB82,                                // mcycle(h) minstret(h)
      12'hF11, 12'hF12, 12'hF13, 12'hF14, 12'hF15,                       // identification
      12'hC00, 12'hC02, 12'hC80, 12'hC82:    csr_exists = 1'b1;          // cycle(h) instret(h)
      12'h7A0, 12'h7A1, 12'h7A2, 12'h7A4:    csr_exists = TRIGGERS;
      12'b1011_?00?_????:                    csr_exists = (a[4:0] >= 5'd3);   // mhpmcounter(h) 3..31
      12'b0011_001?_????:                    csr_exists = (a[4:0] >= 5'd3);   // mhpmevent 3..31
      12'h306, 12'h30A, 12'h31A:             csr_exists = SECURE;        // mcounteren menvcfg(h)
      12'h302, 12'h000, 12'h004, 12'h005,                                // medeleg, user-trap CSRs
      12'h040, 12'h041, 12'h042, 12'h043, 12'h044: csr_exists = SECURE && USER_TRAPS;
      12'h747, 12'h757,                                                  // mseccfg(h)
      12'b0011_1010_00??, 12'b0011_1011_????: csr_exists = SECURE && (NPMP > 0);   // pmpcfg0..3, pmpaddr0..15
      default:                               csr_exists = 1'b0;
    endcase
  endfunction

  // The register fields of the other SYSTEM instructions are checked at the same place, so that X
  // gets one bit for all of them: ECALL, EBREAK, xRET and WFI exist only with rd = rs1 = 0, and
  // there is nothing with funct3 = 100.
  function automatic logic sys_fields_ok(input logic [31:0] i);
    sys_fields_ok = (i[13:12] != 2'b00) ? csr_exists(i[31:20]) : ({i[19:14], i[11:7]} == 11'd0);
  endfunction

  // Sequential flow. If the next instruction starts in the upper half of the word
  // just read, that half is either compressed (same word again) or the start of a
  // 32-bit instruction: it is saved and the following word is fetched, so straight
  // line code never loses a cycle to an unaligned instruction.
  wire        next_in_hi = straddle || (!pc[1] && lo_comp);
  wire        seq_strad  = next_in_hi && !hi_comp;
  wire        seq_same   = next_in_hi &&  hi_comp;
  wire [XLEN-1:2] faddr_p1 = faddr + 30'd1;
  wire [XLEN-1:0] pc_seq;            // address after the instruction being fetched
  generate if (SMALL) begin : g_pcseq_small
    // pc[31:2] + 1 is already there: faddr while an instruction straddles, else faddr + 1
    wire stay = is_comp_f && !pc[1];
    assign pc_seq = {stay ? pc[XLEN-1:2] : straddle ? faddr : faddr_p1, pc[1] ^ is_comp_f, 1'b0};
  end else begin : g_pcseq
    wire [XLEN-1:0] pc_p2 = pc + 32'd2;
    wire [XLEN-1:0] pc_p4 = pc + 32'd4;
    assign pc_seq = is_comp_f ? pc_p2 : pc_p4;
  end endgenerate

  logic [XLEN-1:2] faddr_n;
  always_comb begin
    if      (rdr_q)                            faddr_n = rdr_tgt_q[XLEN-1:2];
    else if (dbg_resume_now)                   faddr_n = dpc[XLEN-1:2];
    else if (if_pred_taken && !need_straddle)  faddr_n = if_pred_target[XLEN-1:2];
    else if (seq_same)                         faddr_n = faddr;
    else                                       faddr_n = faddr_p1;
  end
  // While the front end holds, the memory is not clocked and keeps its output, so the
  // stall logic never enters the address path.
  assign imem_addr = rst ? RESET_PC : {faddr_n, 2'b00};
  assign imem_en   = rst | rdr_q | dbg_resume_now | !(dbg_freeze | fe_stall);

  always_ff @(posedge clk) begin
    if (rst) begin
      pc <= RESET_PC; faddr <= RESET_PC[XLEN-1:2];
      fx_valid <= 1'b0; straddle <= 1'b0; strad_lo <= 16'h0; fx_len <= 3'd4;
      fx_pred_taken <= 1'b0; fx_pred_target <= '0; fx_ghist <= '0; fx_ctr <= 2'b01;
    end else begin
      if (imem_en) faddr <= faddr_n;
      if (rdr_q) begin
        pc <= rdr_tgt_q; fx_valid <= 1'b0; straddle <= 1'b0;
      end else if (dbg_resume_now) begin
        pc <= dpc; fx_valid <= 1'b0; straddle <= 1'b0;         // resume: refetch at dpc
      end else if (fe_stall) begin
        // hold PC, FX and the straddle state while X or W is busy
      end else if (dbg_freeze) begin
        fx_valid <= 1'b0;                                       // halting/halted: stop fetch
      end else if (need_straddle) begin
        strad_lo <= imem_rdata[31:16]; straddle <= 1'b1; fx_valid <= 1'b0;
      end else begin
        fx_valid       <= 1'b1;
        fx_pc          <= pc;
        fx_instr       <= fetched_instr;
        // The instruction in X now is the one in W when this one executes.
        fx_h1          <= is_comp_f ? c_h1 : w_h1;
        fx_h2          <= is_comp_f ? c_h2 : w_h2;
        fx_len         <= is_comp_f ? 3'd2 : 3'd4;
        fx_sys_ok      <= is_comp_f || sys_fields_ok(raw32);    // compressed: only C.EBREAK
        fx_pred_taken  <= if_pred_taken;
        fx_pred_target <= if_pred_target;
        fx_ghist       <= ghist;
        fx_ctr         <= bht_rd;
        straddle       <= seq_strad && !if_pred_taken;
        strad_lo       <= imem_rdata[31:16];
        pc             <= if_pred_taken ? if_pred_target : pc_seq;
      end
    end
  end

  // ==========================================================================
  // X stage — decode + execute
  // ==========================================================================
  wire [2:0]  funct3 = fx_instr[14:12];
  wire [4:0]  rs1    = fx_instr[19:15];
  wire [4:0]  rs2    = fx_instr[24:20];
  wire [4:0]  rd     = fx_instr[11:7];
  wire [11:0] sys_imm12 = fx_instr[31:20];

  // immediate generator (shared leaf cell)
  logic [XLEN-1:0] imm_i, imm_s, imm_b, imm_u, imm_j, id_imm;
  three_sipp_es_immgen u_imm (.instr(fx_instr),
    .imm_i(imm_i), .imm_s(imm_s), .imm_b(imm_b), .imm_u(imm_u), .imm_j(imm_j));

  logic [XLEN-1:0] rdata1, rdata2, wb_value;   // wb_value driven by W stage
  logic            rf_we;
  logic [4:0]      rf_wa;
  // debug GPR access steals the idle read/write ports while halted
  wire [4:0]       rf_ra1_eff = (dbg_mode && dbg_arv && !dbg_ar_csr)
                                ? dbg_ar_regno[4:0] : rs1;
  wire             rf_we_eff  = dbg_gpr_we | rf_we;
  wire [4:0]       rf_wa_eff  = dbg_gpr_we ? dbg_ar_regno[4:0] : rf_wa;
  wire [XLEN-1:0]  rf_wd_eff  = dbg_gpr_we ? dbg_ar_wdata      : wb_value;
  // no write-through: a value being written is either forwarded (op1/op2) or waited for
  three_sipp_es_regfile #(.WRITE_FIRST(1'b0)) u_rf (
    .clk(clk), .ra1(rf_ra1_eff), .ra2(rs2), .rd1(rdata1), .rd2(rdata2),
    .we(rf_we_eff), .wa(rf_wa_eff), .wd(rf_wd_eff)
  );

  // decode (shared base RV32IMC decoder leaf cell)
  alu_op_e d_alu_op; br_op_e d_br_op; md_op_e d_md_op; wb_sel_e d_wb_sel;
  logic d_use_pc, d_use_imm, d_reg_we, d_mem_re, d_mem_we, d_mem_unsigned;
  logic [1:0] d_mem_width;
  logic d_is_branch, d_is_jal, d_is_jalr, d_is_md, d_is_csr;
  logic d_is_ecall, d_is_ebreak, d_is_mret, d_illegal, d_uses_rs2;

  three_sipp_es_decode #(.ZB(ZB)) u_dec (
    .instr(fx_instr), .imm_i(imm_i), .imm_s(imm_s), .imm_b(imm_b),
    .imm_u(imm_u), .imm_j(imm_j),
    .alu_op(d_alu_op), .br_op(d_br_op), .md_op(d_md_op), .wb_sel(d_wb_sel),
    .use_pc(d_use_pc), .use_imm(d_use_imm), .reg_we(d_reg_we),
    .mem_re(d_mem_re), .mem_we(d_mem_we), .mem_unsigned(d_mem_unsigned),
    .mem_width(d_mem_width), .is_branch(d_is_branch), .is_jal(d_is_jal),
    .is_jalr(d_is_jalr), .is_md(d_is_md), .is_csr(d_is_csr),
    .is_ecall(d_is_ecall), .is_ebreak(d_is_ebreak), .is_mret(d_is_mret),
    .illegal(d_illegal), .uses_rs2(d_uses_rs2), .id_imm(id_imm)
  );

  // ---- RV32 'A' (atomics) inline decode (three_sipp_es_decode untouched) ----------
  // AMO opcode 0101111, funct3=010 (word). Address = rs1 (op1); rd = old memory.
  // No load-use stall needed: 3-SIPP-ESR forwards only W->X, and an AMO stays in W
  // (frozen for its store beat) while a dependent waits in X — so W->X forwarding
  // delivers the AMO result naturally.
  wire        is_amo     = (fx_instr[6:0]==7'b0101111) && (funct3==3'b010);
  wire [4:0]  amo_f5     = fx_instr[31:27];
  wire        is_lr      = is_amo && (amo_f5==5'b00010);   // LR.W
  wire        is_sc      = is_amo && (amo_f5==5'b00011);   // SC.W
  wire        is_amo_rmw = is_amo && !is_lr && !is_sc;      // AMO<op>.W
  wire        amo_valid  = is_amo &&
      ((amo_f5==5'b00010 && rs2==5'd0) ||                   // LR.W (rs2 must be 0)
       (amo_f5==5'b00011) || (amo_f5==5'b00001) ||          // SC / SWAP
       (amo_f5==5'b00000) || (amo_f5==5'b00100) ||          // ADD / XOR
       (amo_f5==5'b01100) || (amo_f5==5'b01000) ||          // AND / OR
       (amo_f5==5'b10000) || (amo_f5==5'b10100) ||          // MIN / MAX
       (amo_f5==5'b11000) || (amo_f5==5'b11100));           // MINU / MAXU

  // FENCE.I instruction (Zifencei extension) triggers pipeline flush and refetch
  wire        is_fencei  = (fx_instr[6:0] == 7'b0001111) && (funct3 == 3'b001);

  // ---- RV32 'N' (user-level trap) URET, inline (three_sipp_es_decode untouched) ----
  // URET = 0x00200073 (funct12=0x002, funct3=0). The shared decoder flags it
  // illegal (it only knows MRET); 3-SIPP-ESR recognises it here when SECURE (the N
  // overlay below owns the user-trap return). Non-SECURE => stays illegal.
  wire        is_uret = SECURE && USER_TRAPS && (fx_instr == 32'h00200073);
  wire        is_system   = (fx_instr[6:0] == 7'b1110011);
  wire        illegal_eff = (d_illegal && !amo_valid && !is_uret) || (is_system && !fx_sys_ok);

  // ---- W stage: multi-beat accesses ------------------------------------------
  // The first word is requested by X. When W needs the bus again X is frozen
  // (mem_beat_stall) and W drives the address phase:
  //   misaligned : beat 0 keeps word 0 and requests word 1, beat 1 completes
  //   AMO<op>    : beat 0 keeps the old word, beat 1 writes op(old, rs2),
  //                beat 2 completes
  wire mem_mis = xw_valid && (xw_mem_re || xw_mem_we) &&
                 ((xw_mem_width==2'd2 && xw_addr_lo!=2'b00) ||
                  (xw_mem_width==2'd1 && xw_addr_lo==2'b11));
  wire             amo_here  = xw_valid && xw_is_amo;
  wire             amo_rmw   = amo_here && xw_is_amo_rmw;
  wire             mis_b0    = mem_mis && (mbeat == 2'd0);
  wire             amo_store = amo_rmw && (mbeat == 2'd1);
  assign mem_beat_stall = mis_b0 || (amo_rmw && (mbeat != 2'd2));
  logic [XLEN-1:0] amo_res;                       // op(old word, rs2)
  generate if (SMALL) begin : g_amo_small
    // one comparator for MIN/MAX/MINU/MAXU: signed operands get their sign bit flipped
    wire amo_sgn = !xw_amo_f5[3];
    wire amo_lt  = {ld_w0[31] ^ amo_sgn, ld_w0[30:0]} < {xw_store_data[31] ^ amo_sgn, xw_store_data[30:0]};
    always_comb unique casez (xw_amo_f5)
      5'b00000: amo_res = ld_w0 + xw_store_data;                                    // ADD
      5'b00100: amo_res = ld_w0 ^ xw_store_data;                                    // XOR
      5'b01100: amo_res = ld_w0 & xw_store_data;                                    // AND
      5'b01000: amo_res = ld_w0 | xw_store_data;                                    // OR
      5'b1????: amo_res = (amo_lt ^ xw_amo_f5[2]) ? ld_w0 : xw_store_data;          // MIN[U] / MAX[U]
      default:  amo_res = xw_store_data;                                            // SWAP
    endcase
  end else begin : g_amo
    always_comb unique case (xw_amo_f5)
      5'b00001: amo_res = xw_store_data;                                              // SWAP
      5'b00000: amo_res = ld_w0 + xw_store_data;                                      // ADD
      5'b00100: amo_res = ld_w0 ^ xw_store_data;                                      // XOR
      5'b01100: amo_res = ld_w0 & xw_store_data;                                      // AND
      5'b01000: amo_res = ld_w0 | xw_store_data;                                      // OR
      5'b10000: amo_res = ($signed(ld_w0) < $signed(xw_store_data)) ? ld_w0 : xw_store_data; // MIN
      5'b10100: amo_res = ($signed(ld_w0) > $signed(xw_store_data)) ? ld_w0 : xw_store_data; // MAX
      5'b11000: amo_res = (ld_w0 < xw_store_data) ? ld_w0 : xw_store_data;            // MINU
      5'b11100: amo_res = (ld_w0 > xw_store_data) ? ld_w0 : xw_store_data;            // MAXU
      default:  amo_res = xw_store_data;
    endcase
  end endgenerate

  always_ff @(posedge clk) begin
    if (rst) begin mbeat <= 2'd0; ld_w0 <= 32'b0; end
    else begin
      if (mem_beat_stall && mbeat == 2'd0) ld_w0 <= dmem_rdata;   // first word
      mbeat <= mem_beat_stall ? (mbeat + 2'd1) : 2'd0;
    end
  end

  // load assembly: {word1,word0} >> off*8, then width-extract
  wire [63:0] ld_comb = mbeat[0] ? {dmem_rdata, ld_w0} : {32'b0, dmem_rdata};
  wire [31:0] ld_sh   = 32'(ld_comb >> {xw_addr_lo, 3'b000});
  wire [7:0]  w_b = ld_sh[7:0];
  wire [15:0] w_h = ld_sh[15:0];
  wire [XLEN-1:0] w_load =
      (xw_mem_width==2'd0) ? (xw_mem_unsigned ? {24'b0,w_b} : {{24{w_b[7]}},w_b}) :
      (xw_mem_width==2'd1) ? (xw_mem_unsigned ? {16'b0,w_h} : {{16{w_h[15]}},w_h}) :
      ld_sh;
  // AMO writeback: LR -> loaded word; SC -> 0 (ok) / 1 (fail); AMO<op> -> old word
  wire [XLEN-1:0] amo_wb = xw_is_lr ? dmem_rdata
                         : xw_is_sc ? {31'd0, !xw_sc_ok}
                         :            ld_w0;
  wire [63:0]     mul_p;
  // MIN/MAX, bit counting and carry-less multiply: evaluated here on registered operands
  wire [XLEN-1:0] late_y;
  generate if (ZB) begin : g_late
    three_sipp_es_bitmanip u_late (.op(xw_alu_op), .a(xw_opa), .b(xw_store_data), .y(late_y));
  end else begin : g_nolate
    assign late_y = '0;
  end endgenerate
  wire [XLEN-1:0] w_wb = amo_here    ? amo_wb
                       : xw_mem_re    ? w_load
                       : xw_is_mul    ? (xw_mul_hi ? mul_p[63:32] : mul_p[31:0])
                       : xw_is_late   ? late_y
                       :                xw_result;

  // ---- operands: forwarding from the X/W register, one-cycle use stall --------
  // If X had to wait, W has moved on (xw_valid = 0) and the register file is current.
  wire w_hit1  = fx_h1 && xw_valid && xw_reg_we;
  wire w_hit2  = fx_h2 && xw_valid && xw_reg_we;
  wire w_late  = xw_mem_re || xw_is_amo || xw_is_mul || xw_is_late;   // value known only at the end of W
  wire [XLEN-1:0] op1 = w_hit1 ? (LOAD_STALL ? xw_result : w_wb) : rdata1;
  wire [XLEN-1:0] op2 = w_hit2 ? (LOAD_STALL ? xw_result : w_wb) : rdata2;
  wire x_uses_rs1 = !(fx_instr[6:0] == OP_LUI || fx_instr[6:0] == OP_AUIPC ||
                      fx_instr[6:0] == OP_JAL);
  wire use_stall  = LOAD_STALL && ex_v && w_late &&
                    ((w_hit1 && x_uses_rs1) || (w_hit2 && (d_uses_rs2 || is_amo)));

  // ---- ALU -----------------------------------------------------------------
  // Operand selection straight from opcode bits (only OP, OP-IMM, LUI and AUIPC use the
  // result): the register operands do not wait for the decoder.
  wire            is_upper = fx_instr[2];                       // LUI / AUIPC
  wire [XLEN-1:0] alu_a = (is_upper && !fx_instr[5]) ? fx_pc : op1;
  wire [XLEN-1:0] alu_b = is_upper ? imm_u : fx_instr[5] ? op2 : imm_i;
  logic [XLEN-1:0] alu_y;
  three_sipp_es_alu #(.ZB(ZB)) u_alu (.op(d_alu_op), .instr(fx_instr), .a(alu_a), .b(alu_b), .y(alu_y));

  // Load/store/JALR address: own adder and own immediate select, so the memory
  // address does not wait for the decoder or the ALU result mux.
  wire [11:0] ea_imm = (fx_instr[6:2] == 5'b01000) ? {fx_instr[31:25], fx_instr[11:7]}   // store
                     : (fx_instr[6:2] == 5'b01011) ? 12'd0                               // atomic
                     :                               fx_instr[31:20];                    // load, JALR
  wire [XLEN-1:0] ea_offs = {{20{ea_imm[11]}}, ea_imm};
  (* keep = "true" *) wire [XLEN-1:0] ea = op1 + ea_offs;

  logic br_taken;
  three_sipp_es_branch #(.SMALL(SMALL)) u_br (.br_op(d_br_op), .a(op1), .b(op2), .taken(br_taken));

  // ---- multiply: partial products registered at the end of X (DSP registers),
  // summed in W ---------------------------------------------------------------
  wire               x_is_mul = d_is_md && !funct3[2];
  wire               x_is_div = d_is_md &&  funct3[2];
  wire               mul_sa = (funct3[1:0] == 2'b01) || (funct3[1:0] == 2'b10);   // MULH, MULHSU
  wire               mul_sb = (funct3[1:0] == 2'b01);                             // MULH
  wire signed [16:0] mul_ah = {mul_sa & op1[31], op1[31:16]};
  wire signed [16:0] mul_bh = {mul_sb & op2[31], op2[31:16]};
  wire signed [16:0] mul_al = {1'b0, op1[15:0]};
  wire signed [16:0] mul_bl = {1'b0, op2[15:0]};
  (* use_dsp = "yes" *) logic signed [33:0] mul_ll, mul_lh, mul_hl, mul_hh;
  always_ff @(posedge clk) begin
    if (!mem_beat_stall) begin
      mul_ll <= mul_al * mul_bl;
      mul_lh <= mul_al * mul_bh;
      mul_hl <= mul_ah * mul_bl;
      mul_hh <= mul_ah * mul_bh;
    end
  end
  wire signed [34:0] mul_mid = mul_lh + mul_hl;
  assign mul_p = {mul_hh[31:0], mul_ll[31:0]} + {{13{mul_mid[34]}}, mul_mid, 16'b0};

  // ---- divide (iterative) ----------------------------------------------------
  logic md_busy, md_done, md_inflight; logic [XLEN-1:0] md_result;
  wire  pmp_stall;                   // SECURE: second PMP lookup of a word-crossing access
  // Without the use stall the operands may come from a load whose second beat is
  // still outstanding: wait for it.
  // Never start again while a finished result waits for X (md_have). Only the second PMP
  // lookup can hold X past the end of the shortest divide: without PMP md_have is always 0,
  // proved in tests/formal/div_restart.sh, so the term exists only with PMP.
  logic md_have;
  localparam bit MD_CAN_WAIT = SECURE && (NPMP > 0);
  wire  md_start = ex_v && x_is_div && !md_inflight && !md_busy && !use_stall && !pmp_stall &&
                   (LOAD_STALL || !mem_beat_stall) && !(MD_CAN_WAIT && md_have);
  three_sipp_es_muldiv #(.FAST(FAST_DIV)) u_md (
    .clk(clk), .rst(rst), .start(md_start),
    .op(d_md_op), .a(op1), .b(op2),
    .busy(md_busy), .done(md_done), .result(md_result)
  );
  always_ff @(posedge clk) begin
    if (rst)           md_inflight <= 1'b0;
    else if (md_done)  md_inflight <= 1'b0;
    else if (md_start) md_inflight <= 1'b1;
  end
  // The quotient appears for one cycle; keep it if X is frozen in that cycle.
  logic [XLEN-1:0] md_keep;
  always_ff @(posedge clk) begin
    if (rst || !ex_freeze) md_have <= 1'b0;
    else if (md_done)      md_have <= 1'b1;
    if (md_done) md_keep <= md_result;
  end
  // A CSR instruction waits until the counters include the instruction before it, and
  // every instruction waits for a CSR write that is still on its way.
  logic  ret_q;                      // an instruction left X in the last cycle
  logic        csr_we_eff;           // CSR write, one cycle after the instruction left X
  logic [11:0] csr_waddr;
  logic  irq_csr_q;                  // mstatus or mie was written: irq_q is current one cycle later
  always_ff @(posedge clk)
    irq_csr_q <= !rst && csr_we_eff && (csr_waddr == CSR_MSTATUS || csr_waddr == CSR_MIE);
  wire   csr_wait = ex_v && (((csr_we_eff || irq_csr_q) && !dbg_mode) || (d_is_csr && ret_q));
  assign x_stall = use_stall || pmp_stall || csr_wait || (ex_v && x_is_div && !md_done && !md_have);

  // effective CSR address multiplexes normal instruction CSR with debug abstract access
  wire [11:0] csr_addr_eff = dbg_mode ? dbg_ar_regno : sys_imm12;
  wire [11:0] u_csr_addr    = csr_addr_eff;   // N user CSRs use the same addr mux
  wire [11:0] trig_csr_addr = csr_addr_eff;   // trigger CSRs use the same addr mux

  // ==========================================================================
  // N-extension: user-level traps (uepc/ucause/utvec/uscratch/utval/ustatus/
  // uie/uip + URET + medeleg delegation to U). INLINED, SECURE-only.
  // ==========================================================================
  // The shared three_sipp_es_csr models only M-mode; it cannot be extended (byte-
  // identical family build). So the N architectural state and the delegate-to-U
  // trap/return semantics live entirely here, layered over the M-mode CSR:
  //   * A synchronous exception taken in U-mode whose cause bit is set in medeleg
  //     is delivered to U-mode: save uepc/ucause/utval, ustatus.UPIE<=UIE, UIE<=0,
  //     redirect to utvec, and priv STAYS U. Because priv doesn't change, the
  //     shared CSR's trap_set is simply suppressed for delegated traps — no need
  //     to touch its priv logic at all.
  //   * URET: ustatus.UIE<=UPIE, UPIE<=1, redirect to uepc, priv stays U.
  //   * medeleg is M-only (addr[9:8]==11) so U writes to it already fault via the
  //     existing csr_priv_fault path.
  //   * The user CSRs (addr[9:8]==00) are U-readable/writable; they never touch
  //     the shared CSR (routed off it, like the trigger CSRs).
  // Non-SECURE builds elaborate none of this (USERTRAPS=0): behaviour identical.
  localparam bit USERTRAPS = SECURE && USER_TRAPS;
  localparam logic [11:0] CSR_USTATUS  = 12'h000;
  localparam logic [11:0] CSR_UIE      = 12'h004;
  localparam logic [11:0] CSR_UTVEC    = 12'h005;
  localparam logic [11:0] CSR_USCRATCH = 12'h040;
  localparam logic [11:0] CSR_UEPC     = 12'h041;
  localparam logic [11:0] CSR_UCAUSE   = 12'h042;
  localparam logic [11:0] CSR_UTVAL    = 12'h043;
  localparam logic [11:0] CSR_UIP      = 12'h044;
  localparam logic [11:0] CSR_MEDELEG  = 12'h302;

  logic [XLEN-1:0] utvec_r, uepc_r, ucause_r, utval_r, uscratch_r, medeleg_r;
  logic            ustatus_uie, ustatus_upie;   // ustatus.UIE (bit0), UPIE (bit4)
  // uie/uip user-interrupt masks are modelled as storage only (no U-mode IRQ
  // delivery in this in-order embedded core — user-timer/soft/ext lines are not
  // routed to U). They read/write-back so software sees architectural CSRs.
  logic [XLEN-1:0] uie_r, uip_r;

  wire is_ucsr = USERTRAPS &&
       ((u_csr_addr==CSR_USTATUS)||(u_csr_addr==CSR_UIE)||(u_csr_addr==CSR_UTVEC)||
        (u_csr_addr==CSR_USCRATCH)||(u_csr_addr==CSR_UEPC)||(u_csr_addr==CSR_UCAUSE)||
        (u_csr_addr==CSR_UTVAL)||(u_csr_addr==CSR_UIP)||(u_csr_addr==CSR_MEDELEG));

  // N CSR read data (overrides the shared csr_rdata for these addresses)
  logic [XLEN-1:0] ucsr_rdata;
  always_comb begin
    unique case (u_csr_addr)
      CSR_USTATUS : ucsr_rdata = {27'b0, ustatus_upie, 3'b0, ustatus_uie};
      CSR_UIE     : ucsr_rdata = uie_r;
      CSR_UTVEC   : ucsr_rdata = utvec_r;
      CSR_USCRATCH: ucsr_rdata = uscratch_r;
      CSR_UEPC    : ucsr_rdata = uepc_r;
      CSR_UCAUSE  : ucsr_rdata = ucause_r;
      CSR_UTVAL   : ucsr_rdata = utval_r;
      CSR_UIP     : ucsr_rdata = uip_r;
      CSR_MEDELEG : ucsr_rdata = medeleg_r;
      default     : ucsr_rdata = '0;
    endcase
  end

  // ==========================================================================
  // Hardware triggers (RISC-V Debug "Sdtrig" / mcontrol6) — INLINED
  // ==========================================================================
  // E-class ships TRIGGERS=2. Rather than instantiate the external
  // three_sipp_es_trigger cell (which is NOT in the shared compliance file-list, so
  // adding it would break the byte-identical build), the same mcontrol6 trigger
  // register file + equal-match logic is inlined here, entirely local to
  // 3-SIPP-ESR. It mirrors three_sipp_es_trigger.sv exactly (see that cell's header for
  // the full mcontrol6 tdata1 layout). Two trigger slots, each selectable as an
  // EXECUTE (PC-match) breakpoint or a LOAD/STORE (address-match) watchpoint.
  // A match with action=1 requests Debug-Mode entry (like ebreak-to-debug);
  // action=0 raises a breakpoint exception. State never touches the shared
  // three_sipp_es_csr, so it elaborates cleanly.
  //
  //   tselect (0x7A0) — selects which slot tdata1/tdata2 addresses.
  //   tdata1  (0x7A1) — per-slot mcontrol6 control (type in [31:28]=6).
  //   tdata2  (0x7A2) — match value (a PC for execute, an address for l/s).
  //   tinfo   (0x7A4) — read-only: bit6 set (mcontrol6 supported).
  //
  // mcontrol6 tdata1 bits used: [31:28]=type(6) [21]=hit0(sticky)
  //   [15:12]=action(0=exc,1=debug) [6]=m(match in M-mode)
  //   [2]=execute [1]=store [0]=load.
  localparam int unsigned NTRIG = 2;
  localparam logic [3:0]  TTYPE_MC6 = 4'h6;
  localparam logic [11:0] CSR_TSELECT = 12'h7A0;
  localparam logic [11:0] CSR_TDATA1  = 12'h7A1;
  localparam logic [11:0] CSR_TDATA2  = 12'h7A2;
  localparam logic [11:0] CSR_TINFO   = 12'h7A4;

  logic [$clog2(NTRIG)-1:0] tselect;
  logic [XLEN-1:0]          tdata1_cfg [0:NTRIG-1];
  logic [NTRIG-1:0]         trig_hit0;
  logic [XLEN-1:0]          tdata2 [0:NTRIG-1];

  wire [XLEN-1:0] tdata1 [0:NTRIG-1];
  generate
    for (genvar g = 0; g < NTRIG; g++) begin : g_tdata1
      assign tdata1[g] = {tdata1_cfg[g][31:22], trig_hit0[g], tdata1_cfg[g][20:0]};
    end
  endgenerate

  wire is_trig_csr = TRIGGERS && ((trig_csr_addr==CSR_TSELECT)||(trig_csr_addr==CSR_TDATA1)||
                                  (trig_csr_addr==CSR_TDATA2)||(trig_csr_addr==CSR_TINFO));

  // trigger CSR read data (overrides the shared csr_rdata for these addresses)
  logic [XLEN-1:0] trig_csr_rdata;
  always_comb begin
    unique case (trig_csr_addr)
      CSR_TSELECT: trig_csr_rdata = {{(XLEN-$clog2(NTRIG)){1'b0}}, tselect};
      CSR_TDATA1 : trig_csr_rdata = tdata1[tselect];
      CSR_TDATA2 : trig_csr_rdata = tdata2[tselect];
      CSR_TINFO  : trig_csr_rdata = 32'h0000_0041; // type6 supported + info-valid
      default    : trig_csr_rdata = '0;
    endcase
  end

  // ---- CSR -----------------------------------------------------------------
  wire  [1:0]      csr_fn = funct3[1:0];
  wire             csr_imm_mode = funct3[2];
  wire  [XLEN-1:0] csr_src = csr_imm_mode ? {27'b0, rs1} : op1;
  logic [XLEN-1:0] csr_rdata, csr_wval;
  // effective CSR read: trigger CSRs (0x7A0..0x7A2/0x7A4) come from the local
  // trigger file, N user CSRs (ustatus/uie/utvec/... + medeleg) from the local N
  // overlay, everything else from the shared three_sipp_es_csr.
  wire [XLEN-1:0] csr_rd_eff = is_trig_csr ? trig_csr_rdata :
                               is_ucsr     ? ucsr_rdata     : csr_rdata;
  always_comb unique case (csr_fn)
    2'b01:  csr_wval = csr_src;
    2'b10:  csr_wval = csr_rd_eff |  csr_src;
    2'b11:  csr_wval = csr_rd_eff & ~csr_src;
    default: csr_wval = csr_rd_eff;
  endcase
  wire csr_do_write = d_is_csr &&
       !((csr_fn != 2'b01) && (csr_imm_mode ? (rs1==5'd0) : (rs1==5'd0)));

  // ---- privilege + PMP (security: M/U memory isolation) --------------------
  // SECURE-only. The shared three_sipp_es_csr owns priv/PMP architectural state; two
  // combinational three_sipp_es_pmp checkers validate the fetch address (fx_pc) and the
  // load/store address (alu_y) — both known here in X, exactly where every other
  // synchronous trap resolves. Default (SECURE=0) ties everything off: priv stays
  // M, no PMP logic, behaviour byte-identical.
  wire [1:0]   cur_priv;
  wire         fetch_m, data_m, mmwp_w, mml_w;
  wire [127:0] pmpcfg_w;
  wire [511:0] pmpaddr_w;
  wire acc_load_fault, acc_store_fault;
  wire [XLEN-1:0] fault_pc, fault_addr;   // an access that spans two words reports the part that faulted
  // Privileged-operation faults from U-mode (all illegal-instruction traps):
  //  - access to a CSR above User level (address bits [9:8] != 00)
  //  - MRET (a trap-return instruction; only legal in M-mode)
  // In any mode, a CSR instruction that writes a read-only CSR (address bits
  // [11:10] == 11, e.g. cycle / mhartid) is an illegal instruction.
  // Checked here, not in the shared CSR/decode leaf cells, so they stay untouched.
  wire priv_low        = SECURE && (cur_priv != 2'b11);
  // (cycle/instret too: mcounteren is hardwired to 0, so U-mode may not read them)
  wire csr_priv_fault  = priv_low && d_is_csr && ((sys_imm12[9:8] != 2'b00) || (sys_imm12[11:10] == 2'b11));
  wire mret_priv_fault = priv_low && d_is_mret;
  wire csr_ro_fault    = d_is_csr && csr_do_write && (sys_imm12[11:10] == 2'b11);
  //  - WFI when mstatus.TW is set
  wire mstatus_tw;
  wire wfi_priv_fault  = priv_low && mstatus_tw && (fx_instr == 32'h10500073);
  wire priv_fault      = csr_priv_fault | mret_priv_fault | csr_ro_fault | wfi_priv_fault;
  // Data access checked by the PMP: loads/stores use the ALU address; AMO / LR /
  // SC address memory with rs1 (op1) and are checked the same way (LR = read,
  // SC = write, AMO<op> = read + write, reported as a store/AMO access fault).
  wire [XLEN-1:0] ls_addr = ea;
  wire            ls_re   = d_mem_re | (amo_valid & !is_sc);
  wire            ls_we   = d_mem_we | (amo_valid & !is_lr);
  generate if (SECURE && NPMP > 0) begin : g_pmp
    wire pmp_fetch_fault, pmp_data_fault;
    // Every byte must be permitted. PMP granularity is 4 bytes, so an access inside
    // one word needs one lookup; one that spans two words is looked up twice.
    wire [2:0] ls_last  = {1'b0, ls_addr[1:0]} + ((d_mem_width == 2'd2) ? 3'd3 :
                                                  (d_mem_width == 2'd1) ? 3'd1 : 3'd0);
    wire       ls_span  = (d_mem_re || d_mem_we) && ls_last[2];
    wire       if_span  = fx_pc[1] && (fx_len == 3'd4);
    logic      pmp_b2, ff_q, df_q, ls_span_q;    // second lookup, result of the first
    logic [XLEN-1:2] ls_next, if_next;
    always_ff @(posedge clk) begin
      if (rst) pmp_b2 <= 1'b0;
      else     pmp_b2 <= pmp_stall ? 1'b1 : (ex_freeze && pmp_b2);
      if (pmp_stall) begin
        ff_q <= pmp_fetch_fault; df_q <= pmp_data_fault; ls_span_q <= ls_span;
        ls_next <= ls_span ? ls_addr[XLEN-1:2] + 30'd1 : ls_addr[XLEN-1:2];
        if_next <= if_span ? fx_pc[XLEN-1:2] + 30'd1 : fx_pc[XLEN-1:2];
      end
    end
    // Not before a CSR write in front of this instruction has arrived (csr_wait): both lookups
    // must use the new rules and the new privilege.
    assign pmp_stall = ex_v && (ls_span || if_span) && !pmp_b2 && !use_stall && !mem_beat_stall && !csr_wait;
    wire [XLEN-1:0] if_chk = pmp_b2 ? {if_next, 2'b00} : fx_pc;
    wire [XLEN-1:0] ls_chk = pmp_b2 ? {ls_next, 2'b00} : ls_addr;
    three_sipp_es_pmp #(.NPMP(NPMP)) u_pmp_if (    // instruction-fetch check
      .cfg(pmpcfg_w[8*NPMP-1:0]), .addrreg(pmpaddr_w[32*NPMP-1:0]),
      .addr(if_chk), .priv_m(fetch_m), .mmwp(mmwp_w), .mml(mml_w), .do_r(1'b0), .do_w(1'b0), .do_x(1'b1),
      .fault(pmp_fetch_fault)
    );
    three_sipp_es_pmp #(.NPMP(NPMP)) u_pmp_ls (    // load/store check (post-address)
      .cfg(pmpcfg_w[8*NPMP-1:0]), .addrreg(pmpaddr_w[32*NPMP-1:0]),
      .addr(ls_chk), .priv_m(data_m), .mmwp(mmwp_w), .mml(mml_w),
      .do_r(ls_re), .do_w(ls_we), .do_x(1'b0),
      .fault(pmp_data_fault)
    );
    assign fault_pc   = (pmp_b2 && !ff_q && if_span)   ? {if_next, 2'b00} : fx_pc;
    assign fault_addr = (pmp_b2 && !df_q && ls_span_q) ? {ls_next, 2'b00} : ls_addr;
    assign acc_fetch_fault = ex_v && (pmp_fetch_fault || (pmp_b2 && ff_q));
    assign acc_load_fault  = ex_v && ls_re && !ls_we && (pmp_data_fault || (pmp_b2 && df_q));
    assign acc_store_fault = ex_v && ls_we && (pmp_data_fault || (pmp_b2 && df_q));
  end else begin : g_nopmp
    assign pmp_stall       = 1'b0;
    assign fault_pc        = fx_pc;
    assign fault_addr      = ls_addr;
    assign acc_fetch_fault = 1'b0;
    assign acc_load_fault  = 1'b0;
    assign acc_store_fault = 1'b0;
  end endgenerate
  wire acc_fault = acc_fetch_fault | acc_load_fault | acc_store_fault;

  // per-slot decode helpers
  function automatic logic slot_en    (input [XLEN-1:0] d1);
    slot_en = (d1[31:28]==TTYPE_MC6) && d1[6];               // type6 + match-in-M
  endfunction
  function automatic logic slot_exec  (input [XLEN-1:0] d1); slot_exec  = d1[2]; endfunction
  function automatic logic slot_store (input [XLEN-1:0] d1); slot_store = d1[1]; endfunction
  function automatic logic slot_load  (input [XLEN-1:0] d1); slot_load  = d1[0]; endfunction
  function automatic logic slot_action(input [XLEN-1:0] d1); slot_action= d1[12]; endfunction

  // base + offs == k, without computing the sum: bit i matches when a^b^k equals the
  // carry that a, b and k imply from bit i-1 (one 6-input function per bit).
  function automatic logic sum_eq(input [XLEN-1:0] a, input [XLEN-1:0] b, input [XLEN-1:0] k);
    logic [XLEN-1:0] c;
    c      = {(a[XLEN-2:0] & b[XLEN-2:0]) | ((a[XLEN-2:0] | b[XLEN-2:0]) & ~k[XLEN-2:0]), 1'b0};
    sum_eq = ((a ^ b ^ k) == c);
  endfunction

  // ---- combinational match over both slots (equal-match only) --------------
  // chk_valid gates on a real X-stage instruction that is NOT already frozen,
  // architecturally trapping, or in/entering debug. Execute matches fx_pc;
  // load/store matches the data address alu_y.
  wire trig_chk_valid = TRIGGERS && ex_v && !ex_freeze && !dbg_mode && !irq_now;
  wire trig_mem_re    = ls_re;
  wire trig_mem_we    = ls_we;

  // The PC match is known early in X, the address match late. Only logic that memory
  // instructions use may depend on the late part (see x_kill_early).
  logic             trig_x_hit, trig_x_act, trig_d_hit, trig_d_act;
  logic [NTRIG-1:0] trig_fire_mask;
  always_comb begin
    trig_x_hit = 1'b0; trig_x_act = 1'b0; trig_d_hit = 1'b0; trig_d_act = 1'b0;
    trig_fire_mask = '0;
    for (int tg = NTRIG-1; tg >= 0; tg = tg - 1) begin      // the lowest slot wins
      if (trig_chk_valid && slot_en(tdata1[tg])) begin
        if (slot_exec(tdata1[tg]) && (fx_pc == tdata2[tg])) begin
          trig_x_hit = 1'b1; trig_x_act = slot_action(tdata1[tg]); trig_fire_mask[tg] = 1'b1;
        end
        if (((slot_load(tdata1[tg])  && trig_mem_re) ||
             (slot_store(tdata1[tg]) && trig_mem_we)) &&
            sum_eq(op1, ea_offs, tdata2[tg])) begin
          trig_d_hit = 1'b1; trig_d_act = slot_action(tdata1[tg]); trig_fire_mask[tg] = 1'b1;
        end
      end
    end
  end
  wire trig_x_dbg = trig_x_hit &&  trig_x_act;        // action=1 -> enter debug
  wire trig_x_exc = trig_x_hit && !trig_x_act;        // action=0 -> breakpoint exception
  wire trig_d_dbg = !trig_x_hit && trig_d_hit &&  trig_d_act;
  wire trig_d_exc = !trig_x_hit && trig_d_hit && !trig_d_act;
  wire trig_fire  = trig_x_hit || trig_d_hit;
  assign trig_to_debug = trig_x_dbg || trig_d_dbg;
  wire trig_to_exc     = trig_x_exc || trig_d_exc;
  wire [XLEN-1:0] trig_tval_w = trig_x_hit ? fx_pc : ea;

  // ---- traps ---------------------------------------------------------------
  // illegal (incl. U-mode M-CSR access) | ecall (priv-aware cause) | ebreak |
  // PMP access faults (fetch=1 / load=5 / store=7). A fetch fault takes priority
  // (the instruction never legitimately executes); mtval carries the faulting
  // address (fetch->pc, load/store->addr) or the faulting instruction word.
  // A hardware-trigger with action=1 (trig_to_debug) enters Debug Mode and is
  // handled by the debug FSM (never becomes an architectural trap). A trigger
  // with action=0 (trig_to_exc) raises a breakpoint exception, folded in here.
  wire illegal_all = illegal_eff | priv_fault;
  wire amo_misaligned = amo_valid && (op1[1:0] != 2'b00);      // atomics must be aligned
  wire arch_trap = ex_v && (illegal_all | d_is_ecall | amo_misaligned |
                                (d_is_ebreak & ~dcsr_ebreakm) | acc_fault);
  wire ex_trap = (arch_trap || trig_to_exc) && !trig_to_debug && !irq_now;
  // Everything that stops an instruction which does not access memory. CSR writes, xRET,
  // jumps and predictor updates use this one, so they do not wait for the address.
  wire x_kill_early = (ex_v && (illegal_all | d_is_ecall | (d_is_ebreak & ~dcsr_ebreakm) |
                                acc_fetch_fault)) || trig_x_hit || ebreak_to_debug || irq_now;
  wire x_go_early   = ex_v && !ex_freeze && !x_kill_early;
  wire [3:0] ex_cause = acc_fetch_fault ? 4'd1  :                    // instr access-fault
                        illegal_all      ? CAUSE_ILLEGAL :
                        d_is_ecall        ? (cur_priv==2'b00 ? 4'd8 : CAUSE_ECALL_M) :
                        d_is_ebreak       ? CAUSE_BREAKPOINT :
                        amo_misaligned    ? (is_lr ? 4'd4 : 4'd6) :   // load / store-AMO misaligned
                        acc_load_fault    ? 4'd5  :                   // load access-fault
                        acc_store_fault   ? 4'd7  :                   // store access-fault
                        trig_to_exc       ? CAUSE_BREAKPOINT : CAUSE_ILLEGAL;
  // Same order as ex_cause. For an illegal instruction: its bits; 0 for a compressed one,
  // because only the expanded form is known here.
  wire [XLEN-1:0] ex_tval = acc_fetch_fault              ? fault_pc :
                            illegal_all                  ? ((fx_len == 3'd2) ? 32'b0 : fx_instr) :
                            d_is_ecall                   ? 32'b0 :
                            d_is_ebreak                  ? fx_pc :
                            amo_misaligned               ? ls_addr :
                            (acc_load_fault|acc_store_fault) ? fault_addr :
                            trig_to_exc                  ? trig_tval_w : 32'b0;
  logic [XLEN-1:0] mtvec_w, mepc_w;
  wire             irq_req;
  wire [3:0]       irq_cause;
  // An interrupt is taken in front of the instruction in X: that instruction is dropped
  // before it has any effect, and mepc points at it. So it does not matter what it is, and an
  // interrupt that the previous instruction enabled (CSR write, MRET) is never late.
  // The decision comes from a register. It is up to date for every instruction in X: after
  // a trap or MRET two bubbles pass, and csr_wait holds X long enough after a write to
  // mstatus or mie. While single-stepping, interrupts are off (dcsr.stepie = 0). A halt
  // request does not hide an interrupt: the hart then halts at the handler.
  logic       irq_q;
  logic [3:0] irq_cause_q;
  always_ff @(posedge clk) begin
    irq_q       <= irq_req && !rst;
    irq_cause_q <= irq_cause;
  end
  assign irq_now = irq_q && !step_active;
  wire take_irq  = ex_v && !ex_freeze && irq_now;
  wire [XLEN-1:0] seq_nx = fx_pc + {29'd0, fx_len};
  wire [XLEN-1:0] jalr_t = {ea[XLEN-1:1], 1'b0};
  wire [XLEN-1:0] btgt   = fx_pc + (d_is_jal ? imm_j : imm_b);
  wire            br_actual_taken = d_is_jal || (d_is_branch && br_taken);
  wire [XLEN-1:0] br_actual_next  = br_actual_taken ? btgt : seq_nx;
  wire [XLEN-1:0] x_next_pc       = d_is_jalr ? jalr_t : br_actual_next;

  // ---- N-extension: delegate-to-U decision ---------------------------------
  // A synchronous exception taken in U-mode is delivered to U iff its cause bit
  // is set in medeleg. (Interrupts are never delegated here — no U-mode IRQ
  // delivery in this core.) A delegated trap keeps priv=U, so the shared CSR's
  // M-mode trap machinery is simply suppressed (deleg gates trap_set below).
  wire deleg_trap = USERTRAPS && (cur_priv==2'b00) && ex_trap && !ex_freeze &&
                    medeleg_r[ex_cause];
  // shared (M-mode) trap fires for any non-delegated exception or a taken IRQ
  wire m_trap_set = (ex_trap && !ex_freeze && !deleg_trap) || take_irq;

  // the effective CSR write-enable (normal committing CSR instr, or debug write)
  // The write itself happens one cycle later, from registers. The next instruction
  // waits for it (csr_wait), so it sees the new state.
  wire csr_we_x     = dbg_mode ? dbg_csr_we : (csr_do_write && x_go_early);
  logic [XLEN-1:0] csr_wdata_eff;
  logic            w_is_trig_csr, w_is_ucsr;
  always_ff @(posedge clk) begin
    csr_we_eff    <= csr_we_x && !rst;
    csr_waddr     <= csr_addr_eff;
    csr_wdata_eff <= dbg_mode ? dbg_ar_wdata : csr_wval;
    w_is_trig_csr <= is_trig_csr;
    w_is_ucsr     <= is_ucsr;
  end
  // trigger CSR writes are handled by the local trigger file; route the
  // write there when the target is a trigger CSR, and keep it off the shared CSR.
  wire trig_csr_we = csr_we_eff && w_is_trig_csr;
  // N user-CSR writes are handled by the local N block; route them there and keep
  // them off the shared CSR (which returns 0 for these addresses).
  wire ucsr_we = csr_we_eff && w_is_ucsr;
  // trigger + N reads override the shared CSR read (both normal-EX and debug paths)
  assign dbg_ar_rdata = !dbg_ar_csr           ? rdata1    :  // GPR (rf_ra1 = regno)
                        (dbg_ar_regno==12'h7b0) ? dcsr_val :
                        (dbg_ar_regno==12'h7b1) ? dpc      :
                        (dbg_ar_regno==12'h7b2) ? dscratch0:
                        is_trig_csr             ? trig_csr_rdata :
                        is_ucsr                 ? ucsr_rdata :
                        csr_rdata;                            // CSR (addr = regno)

  // ---- trigger CSR write + sticky hit0 -------------------------------------
  // Write-enable is qualified the same way the shared CSR write is: a committing
  // CSR instruction in normal mode, or a debug abstract CSR write while halted.
  always_ff @(posedge clk) begin
    if (rst) begin
      tselect <= '0;
      trig_hit0 <= '0;
      for (int tg = 0; tg < NTRIG; tg = tg + 1) begin
        tdata1_cfg[tg] <= {TTYPE_MC6, 28'd0};   // type=6, all disabled
        tdata2[tg]     <= '0;
      end
    end else begin
      if (trig_csr_we) begin
        unique case (csr_waddr)
          CSR_TSELECT: if (csr_wdata_eff < NTRIG) tselect <= csr_wdata_eff[$clog2(NTRIG)-1:0];
          CSR_TDATA1 : begin
            tdata1_cfg[tselect] <= {TTYPE_MC6, csr_wdata_eff[27:0]}; // force type6
            trig_hit0[tselect]  <= csr_wdata_eff[21];                 // software write
          end
          CSR_TDATA2 : tdata2[tselect] <= csr_wdata_eff;
          default    : ;
        endcase
      end
      // sticky hit0 (bit 21) on the slot(s) that fired and were acted upon
      if (trig_fire) begin
        for (int tg = 0; tg < NTRIG; tg = tg + 1)
          if (trig_fire_mask[tg]) trig_hit0[tg] <= 1'b1;
      end
    end
  end

  // Trap entry is decided in X and recorded one cycle later, in the cycle that
  // flushes the pipeline anyway (rdr_q), so the CSR file sees only registers.
  logic            tq_m, tq_u, tq_irq, tq_mret;
  logic [3:0]      tq_cause;
  logic [XLEN-1:0] tq_epc, tq_tval;
  always_ff @(posedge clk) begin
    if (rst) begin tq_m <= 1'b0; tq_u <= 1'b0; end
    else     begin tq_m <= m_trap_set; tq_u <= deleg_trap; end
    tq_mret  <= !rst && d_is_mret && x_go_early;
    tq_irq   <= take_irq;
    tq_cause <= irq_now ? irq_cause_q : ex_cause;
    tq_epc   <= fx_pc;
    tq_tval  <= irq_now ? '0 : ex_tval;   // 0 unless the instruction traps
  end

  // ---- N-extension architectural state: write + delegated-trap + URET -------
  generate if (USERTRAPS) begin : g_ntrap
    always_ff @(posedge clk) begin
      if (rst) begin
        utvec_r<='0; uepc_r<='0; ucause_r<='0; utval_r<='0; uscratch_r<='0;
        medeleg_r<='0; uie_r<='0; uip_r<='0; ustatus_uie<=1'b0; ustatus_upie<=1'b0;
      end else begin
        // priority: a delegated trap / URET this cycle over a software CSR write
        if (tq_u) begin
          uepc_r       <= tq_epc;
          ucause_r     <= {28'b0, tq_cause};
          utval_r      <= tq_tval;
          ustatus_upie <= ustatus_uie;   // save UIE
          ustatus_uie  <= 1'b0;          // disable U interrupts in handler
        end else if (is_uret && x_go_early) begin
          ustatus_uie  <= ustatus_upie;  // restore UIE
          ustatus_upie <= 1'b1;
        end else if (ucsr_we) begin
          unique case (csr_waddr)
            CSR_USTATUS : begin ustatus_uie<=csr_wdata_eff[0]; ustatus_upie<=csr_wdata_eff[4]; end
            CSR_UIE     : uie_r      <= csr_wdata_eff;
            CSR_UTVEC   : utvec_r    <= csr_wdata_eff;
            CSR_USCRATCH: uscratch_r <= csr_wdata_eff;
            CSR_UEPC    : uepc_r     <= csr_wdata_eff;
            CSR_UCAUSE  : ucause_r   <= csr_wdata_eff;
            CSR_UTVAL   : utval_r    <= csr_wdata_eff;
            CSR_UIP     : uip_r      <= csr_wdata_eff;
            CSR_MEDELEG : medeleg_r  <= csr_wdata_eff;
            default     : ;
          endcase
        end
      end
    end
  end else begin : g_no_ntrap
    // tie N state to 0 so reads are clean and delegation never fires
    always_comb begin
      utvec_r='0; uepc_r='0; ucause_r='0; utval_r='0; uscratch_r='0;
      medeleg_r='0; uie_r='0; uip_r='0; ustatus_uie=1'b0; ustatus_upie=1'b0;
    end
  end endgenerate

  wire x_go       = ex_v && !ex_freeze && !ex_trap && !to_debug_now && !irq_now;   // leaves X and takes effect
  // Counted one cycle after the instruction leaves X (csr_wait hides the delay). A
  // trapping instruction does not retire.
  logic evq_br, evq_tk, evq_ld, evq_st;
  always_ff @(posedge clk) begin
    ret_q  <= !rst && x_go;
    evq_br <= x_go && d_is_branch;
    evq_tk <= x_go && d_is_branch && br_taken;
    evq_ld <= x_go && ls_re;
    evq_st <= x_go && ls_we;
  end
  three_sipp_es_csr #(.MISA_VAL((32'b01<<30)|(1<<8)|(1<<12)|(1<<2)|(32'(ZB)<<1)|(1<<0)),  // RV32IMAC + Zbb (B)
                .U_MODE(SECURE), .PMP_REGIONS(SECURE ? NPMP : 0), .HPM(HPM)) u_csr (   // secure opt
    .clk(clk), .rst(rst),
    .csr_addr(csr_addr_eff), .csr_rdata(csr_rdata),
    .csr_we(csr_we_eff && !w_is_trig_csr && !w_is_ucsr), .csr_waddr(csr_waddr),
    .csr_wdata(csr_wdata_eff),
    .priv_o(cur_priv), .fetch_m_o(fetch_m), .data_m_o(data_m), .mmwp_o(mmwp_w), .mml_o(mml_w),
    .pmpcfg_o(pmpcfg_w), .pmpaddr_o(pmpaddr_w),
    // delegated-to-U exceptions are handled by the local N block, not the M CSR
    .trap_set(tq_m), .trap_cause(tq_cause), .trap_interrupt(tq_irq),
    .trap_epc(tq_epc), .trap_tval(tq_tval),
    .mret(tq_mret), .retire(ret_q),
    .ev_branch(evq_br), .ev_brtaken(evq_tk), .ev_load(evq_ld), .ev_store(evq_st),
    .irq_timer(irq_timer), .irq_soft(irq_soft), .irq_ext(irq_ext),
    .irq_req(irq_req), .irq_cause(irq_cause),
    .tw_o(mstatus_tw), .mtvec_o(mtvec_w), .mepc_o(mepc_w)
  );

  // ---- redirect ------------------------------------------------------------
  wire            pred_tgt_ok     = (fx_pred_target == btgt);
  // Fetch followed fx_pred_target if predicted taken, seq_nx otherwise. An ordinary
  // instruction can carry a stale BTB prediction after code was modified (FENCE.I);
  // it has to be corrected as well.
  wire            is_cti          = d_is_branch | d_is_jal | d_is_jalr;
  wire            br_mispredict   = br_actual_taken ? !(fx_pred_taken && pred_tgt_ok)
                                                    : fx_pred_taken;
  // JALR target against the prediction, without waiting for the sum
  wire            jalr_ok = fx_pred_taken &&
                            sum_eq(op1, ea_offs, {fx_pred_target[XLEN-1:1], op1[0] ^ ea_offs[0]});
  always_comb begin
    redirect = 1'b0;
    if (ex_v && !ex_freeze)
      redirect = ex_trap || take_irq || is_uret || d_is_mret || is_fencei ||
                 (d_is_jalr ? !jalr_ok : (d_is_jal || d_is_branch) ? br_mispredict : fx_pred_taken);
    // delegated-to-U exceptions vector to utvec, others to mtvec (see rdr_tgt_q)
    if      (is_uret)   redirect_target = uepc_r;
    else if (d_is_mret) redirect_target = mepc_w;
    else                redirect_target = x_next_pc;
  end

  // Applied from a register: this cuts compare -> next PC -> memory address in two.
  // ex_v squashes the instruction that entered X meanwhile, so nothing on the wrong
  // path has a side effect. The trap decision is late, so it selects between registers.
  always_ff @(posedge clk) begin
    if (rst) rdr_q <= 1'b0;
    else     rdr_q <= redirect || to_debug_now;   // debug entry: refetch point = this instruction
    rdr_ctl_q  <= redirect_target;
    rdr_trap_q <= ex_trap || take_irq;
    rdr_dbg_q  <= to_debug_now;
  end
  assign rdr_tgt_q = rdr_dbg_q ? dpc_cap : rdr_trap_q ? (tq_u ? utvec_r : mtvec_w) : rdr_ctl_q;

  // ---- return address stack maintenance --------------------------------------
  wire x_rd_link  = (rd  == 5'd1) || (rd  == 5'd5);
  wire x_rs1_link = (rs1 == 5'd1) || (rs1 == 5'd5);
  wire x_is_ret   = d_is_jalr && x_rs1_link && !x_rd_link;
  wire x_is_call  = (d_is_jal || d_is_jalr) && x_rd_link;
  wire [RAS_PW-1:0] ras_ptr_m2 = ras_ptr - 3'd2;
  always_ff @(posedge clk) begin
    if (rst) begin
      ras_ptr <= '0; ras_cnt <= '0; ras_valid <= 1'b0; ras_top <= '0;
    end else if (BPRED && x_go_early) begin
      if (x_is_call) begin
        ras[ras_ptr] <= seq_nx[XLEN-1:1];
        ras_top      <= seq_nx[XLEN-1:1];
        ras_ptr      <= ras_ptr + 1'b1;
        ras_valid    <= 1'b1;
        if (ras_cnt != RAS_N) ras_cnt <= ras_cnt + 1'b1;
      end else if (x_is_ret && ras_valid) begin
        ras_top   <= ras[ras_ptr_m2];
        ras_ptr   <= ras_ptr - 1'b1;
        ras_cnt   <= ras_cnt - 1'b1;
        ras_valid <= (ras_cnt > 1);
      end
    end
  end

  // ---- branch-predictor update signals (driven from X) ---------------------
  // Registered: the predictor tables are written one cycle after the branch
  // resolves, which takes their logic off the trap-decision path.  Only
  // prediction timing changes; X still checks every prediction.
  always_ff @(posedge clk) begin
    bp_upd_en     <= !rst && x_go_early && is_cti;
    bp_upd_cond   <= d_is_branch;
    bp_upd_taken  <= d_is_jalr || br_actual_taken;
    bp_upd_ret    <= x_is_ret;
    bp_upd_pc     <= fx_pc;
    bp_upd_target <= d_is_jalr ? jalr_t : btgt;
    bp_upd_ghist  <= fx_ghist;
    bp_upd_ctr    <= fx_ctr;
  end

  // ---- branch-predictor state update (BHT gshare + BTB + GHR) --------------
  generate if (BPRED) begin : g_bpred
    wire [BHT_BITS-1:0] bht_wr_idx = bp_upd_pc[BHT_BITS:1] ^ BHT_BITS'(bp_upd_ghist);
    wire [BTB_BITS-1:0] btb_wr_idx = btb_idx(bp_upd_pc);
    wire [1:0] ctr_n = bp_upd_taken ? ((bp_upd_ctr == 2'b11) ? 2'b11 : bp_upd_ctr + 2'b01)
                                    : ((bp_upd_ctr == 2'b00) ? 2'b00 : bp_upd_ctr - 2'b01);
    // Counters start weakly not-taken; a wrong start value only costs cycles.
    integer bi;
    initial for (bi = 0; bi < BHT_ENTRIES; bi = bi + 1) bht[bi] = 2'b01;
    if (SMALL) begin : g_btbinit
      integer bj;
      initial for (bj = 0; bj < BTB_ENTRIES; bj = bj + 1) btb_typ[bj] = BT_NONE;
    end
    always_ff @(posedge clk) begin
      if (bp_upd_en && bp_upd_cond) bht[bht_wr_idx] <= ctr_n;
      if (bp_upd_en && bp_upd_taken) begin
        btb_tag[btb_wr_idx] <= btb_tagf(bp_upd_pc);
        btb_tgt[btb_wr_idx] <= bp_upd_target[BTB_TGTW:1];
        btb_typ[btb_wr_idx] <= bp_upd_ret ? BT_RET : bp_upd_cond ? BT_BRANCH : BT_JUMP;
      end
      if (rst) begin
        ghist <= '0; btb_valid <= '0;
      end else if (bp_upd_en) begin
        if (bp_upd_cond)  ghist <= {ghist[GHR_BITS-2:0], bp_upd_taken};
        if (bp_upd_taken && !SMALL) btb_valid[btb_wr_idx] <= 1'b1;
      end
    end
  end else begin : g_no_bpred
    assign btb_valid = '0;
    assign ghist = '0;
  end endgenerate

  // ---- X result (non-mem) + store data/be ----------------------------------
  logic [XLEN-1:0] x_result;
  always_comb unique case (d_wb_sel)
    WB_PC4 : x_result = seq_nx;                    // link = PC + (2 or 4)
    WB_CSR : x_result = csr_rd_eff;
    WB_MD  : x_result = md_have ? md_keep : md_result;
    default: x_result = alu_y;
  endcase

  // ---- data-memory address phase ---------------------------------------------
  // LR/SC reservation (single hart), resolved here so SC knows before it writes.
  logic            resv_valid;
  logic [XLEN-1:2] resv_addr;
  wire       sc_ok     = resv_valid && (resv_addr == op1[XLEN-1:2]);
  wire       x_mem_go  = x_go;
  wire       x_re      = d_mem_re || (amo_valid && !is_sc);
  wire       x_we      = d_mem_we || (amo_valid && is_sc && sc_ok);
  wire [1:0] st_off    = ea[1:0];
  wire [3:0] x_be      = !d_mem_we ? 4'b0000 : (d_mem_width==2'd0) ? 4'b0001 :
                         (d_mem_width==2'd1) ? 4'b0011 : 4'b1111;      // unshifted
  wire [3:0] x_lane    = is_amo ? 4'b1111 : (x_be << st_off);
  wire [XLEN-1:0] x_wdata = op2 << {st_off & {2{!is_amo}}, 3'b000};

  always_ff @(posedge clk) begin
    if (rst) resv_valid <= 1'b0;
    else if (x_mem_go) begin
      if (amo_valid && is_lr)            resv_valid <= 1'b1;
      else if (amo_valid || d_mem_we)    resv_valid <= 1'b0;
      if (amo_valid && is_lr) resv_addr <= op1[XLEN-1:2];
    end
  end

  // An instruction that enters debug mode or gives way to an interrupt never advances to W
  wire x_commit = ex_v && !x_stall && !to_debug_now && !irq_now;

  // ==========================================================================
  // X/W register
  // ==========================================================================
  always_ff @(posedge clk) begin
    if (rst) xw_valid <= 1'b0;
    else if (mem_beat_stall) begin
      xw_valid <= xw_valid;      // hold the misaligned load/store in W for its 2nd beat
    end else begin
      xw_valid        <= x_commit;
      xw_pc           <= fx_pc;
      xw_instr        <= fx_instr;
      xw_result       <= (d_mem_re || d_mem_we || amo_valid) ? ea : x_result;
      xw_store_data   <= op2;
      xw_be           <= x_be;
      xw_addr_lo      <= ea[1:0];
      xw_rd           <= rd;
      xw_reg_we       <= (d_reg_we || amo_valid) && !ex_trap;   // AMO/LR/SC write rd
      xw_mem_re       <= d_mem_re && !ex_trap;
      xw_mem_we       <= d_mem_we && !ex_trap;
      xw_mem_width    <= d_mem_width;
      xw_mem_unsigned <= d_mem_unsigned;
      xw_is_amo       <= amo_valid && !ex_trap;
      xw_is_lr        <= is_lr;
      xw_is_sc        <= is_sc;
      xw_is_amo_rmw   <= is_amo_rmw;
      xw_amo_f5       <= amo_f5;
      xw_sc_ok        <= sc_ok;
      xw_is_mul       <= x_is_mul;
      xw_is_late      <= ZB && alu_is_late(d_alu_op) && (d_wb_sel == WB_ALU) && !d_is_md;
      xw_alu_op       <= d_alu_op;
      xw_opa          <= op1;
      xw_mul_hi       <= (funct3[1:0] != 2'b00);
    end
  end

  // ==========================================================================
  // W stage — memory + writeback
  // ==========================================================================
  // second word of a misaligned store: the bytes shifted out of the first one
  wire [63:0] st_win = {32'b0, xw_store_data} << {xw_addr_lo, 3'b000};
  wire [7:0]  be_win = {4'b0, xw_be} << xw_addr_lo;

  assign dmem_addr  = mem_beat_stall ? {xw_result[XLEN-1:2] + (amo_rmw ? 30'd0 : 30'd1), 2'b00}
                                     : {ea[XLEN-1:2], 2'b00};
  assign dmem_re    = mem_beat_stall ? (mis_b0 && xw_mem_re) : (x_mem_go && x_re);
  assign dmem_we    = mem_beat_stall ? ((mis_b0 && xw_mem_we) || amo_store) : (x_mem_go && x_we);
  assign dmem_be    = mem_beat_stall ? (amo_rmw ? 4'b1111 : be_win[7:4]) : x_lane;
  assign dmem_wdata = mem_beat_stall ? (amo_rmw ? amo_res : st_win[63:32]) : x_wdata;

  assign wb_value = w_wb;                 // (also forwarded into X)
  assign rf_we    = xw_valid && xw_reg_we && (xw_rd != 5'd0) && !mem_beat_stall;
  assign rf_wa    = xw_rd;

  assign retire_valid  = xw_valid && !mem_beat_stall;
  assign retire_pc     = xw_pc;
  assign retire_instr  = xw_instr;
  assign retire_rd_we  = rf_we;
  assign retire_rd     = xw_rd;
  assign retire_rd_val = w_wb;

  // ---- debug controller: drain-to-halt / resume / single-step --------------
  always_ff @(posedge clk) begin
    if (rst) begin
      dbg_mode<=1'b0; halt_req<=1'b0; step_active<=1'b0;
      dpc<='0; dscratch0<='0; dcsr_ebreakm<=1'b0; dcsr_step<=1'b0; dcsr_cause<=3'd0;
      dbg_ar_busy<=1'b0; dbg_ar_done<=1'b0; dpc_cap_valid<=1'b0; dpc_cap<='0;
      dbg_trig_cause<=1'b0;
    end else begin
      dbg_ar_done <= 1'b0;
      // abstract Access-Register servicing (while halted)
      if (dbg_do) begin
        dbg_ar_busy <= 1'b1;
        dbg_ar_done <= 1'b1;
        if (dbg_ar_write && dbg_ar_csr) unique case (dbg_ar_regno)
          12'h7b0: begin dcsr_ebreakm<=dbg_ar_wdata[15]; dcsr_step<=dbg_ar_wdata[2]; end
          12'h7b1: dpc       <= dbg_ar_wdata;
          12'h7b2: dscratch0 <= dbg_ar_wdata;
          default: ;
        endcase
      end
      if (!dbg_ar_valid) dbg_ar_busy <= 1'b0;

      // request a halt (external, ebreak, or one-step-done); fetch is already
      // frozen combinationally via dbg_freeze this same cycle.
      if (!dbg_mode) begin
        if (dbg_hreq)        halt_req <= 1'b1;
        // ebreak or trigger (action=1): the matched instruction does not execute
        if (to_debug_now) begin halt_req<=1'b1; dpc_cap<=fx_pc; dpc_cap_valid<=1'b1; dbg_trig_cause<=trig_to_debug; end
        if (step_halt_now)   halt_req <= 1'b1;
      end

      // enter debug mode once the pipeline has drained
      if (halt_req && !dbg_mode && pipe_drained) begin
        dbg_mode      <= 1'b1;
        halt_req      <= 1'b0;
        dpc           <= dpc_cap_valid ? dpc_cap : pc;
        dcsr_cause    <= dpc_cap_valid ? (dbg_trig_cause ? 3'd2 : 3'd1) : (step_active ? 3'd4 : 3'd3);
        step_active   <= 1'b0;
        dpc_cap_valid <= 1'b0;
      end

      // resume (optionally armed for a single step)
      if (dbg_mode && dbg_resumereq) begin
        dbg_mode    <= 1'b0;
        step_active <= dcsr_step;
      end
    end
    if (!DEBUG) begin dbg_mode <= 1'b0; halt_req <= 1'b0; step_active <= 1'b0; dpc_cap_valid <= 1'b0;
      dcsr_ebreakm <= 1'b0; dcsr_step <= 1'b0; dpc <= '0; dscratch0 <= '0; dpc_cap <= '0; end
  end

  // ---- RISC-V Formal Interface --------------------------------------------
`ifdef RISCV_FORMAL
  // Fields captured at the X->W boundary (alongside the main X/W register), so
  // they describe the *retiring* instruction when xw_valid is high in W.
  logic [4:0]      xw_rs1, xw_rs2;
  logic [XLEN-1:0] xw_rs1v, xw_rs2v, xw_pcw, xw_memaddr;
  logic            xw_trap, xw_entry, xw_uses_rs2;
  logic [1:0]      xw_mwidth, xw_mode;
  logic [63:0]     rvfi_order_r;
  logic            rvfi_intr_r;

  // next PC of the X-stage instruction (== pc_rdata of the next retire)
  // architectural next-PC (independent of whether prediction avoided a flush)
  wire [XLEN-1:0] x_pc_wdata = ex_trap ? (deleg_trap ? utvec_r : mtvec_w) : (d_is_branch || d_is_jal) ? br_actual_next
                             : d_is_jalr ? jalr_t
                             : redirect ? redirect_target : seq_nx;

  always_ff @(posedge clk) begin
    if (rst) begin
      rvfi_order_r <= 64'd0; rvfi_intr_r <= 1'b0;
    end else begin
      if (x_commit && !mem_beat_stall) begin
        xw_mode    <= cur_priv;
        xw_rs1     <= rs1;        xw_rs2  <= d_uses_rs2 ? rs2 : 5'd0;
        xw_rs1v    <= op1;        xw_rs2v <= d_uses_rs2 ? op2 : 32'd0;
        xw_pcw     <= x_pc_wdata; xw_trap <= ex_trap;
        xw_entry   <= ex_trap;
        xw_memaddr <= ea;         xw_mwidth <= d_mem_width;
        xw_uses_rs2<= d_uses_rs2;
      end
      if (retire_valid) begin
        rvfi_order_r <= rvfi_order_r + 64'd1;
        rvfi_intr_r  <= xw_entry;   // next retire is the trap handler's first
      end
      if (take_irq) rvfi_intr_r <= 1'b1;   // the dropped instruction does not retire
    end
  end

  // load byte mask from width + low address bits
  wire [3:0] rmask = (xw_mwidth==2'd0) ? (4'b0001 << xw_addr_lo) :
                     (xw_mwidth==2'd1) ? (xw_addr_lo[1] ? 4'b1100 : 4'b0011) : 4'b1111;

  assign rvfi_valid     = retire_valid;
  assign rvfi_order     = rvfi_order_r;
  assign rvfi_insn      = xw_instr;
  assign rvfi_trap      = xw_trap;
  assign rvfi_halt      = 1'b0;
  assign rvfi_intr      = rvfi_intr_r;
  assign rvfi_mode      = xw_mode;
  assign rvfi_ixl       = 2'b01;
  assign rvfi_rs1_addr  = xw_rs1;
  assign rvfi_rs2_addr  = xw_rs2;
  assign rvfi_rs1_rdata = xw_rs1v;
  assign rvfi_rs2_rdata = xw_rs2v;
  assign rvfi_rd_addr   = rf_we ? xw_rd : 5'd0;
  assign rvfi_rd_wdata  = rf_we ? w_wb  : 32'd0;
  assign rvfi_pc_rdata  = xw_pc;
  assign rvfi_pc_wdata  = xw_pcw;
  assign rvfi_mem_addr  = {xw_memaddr[XLEN-1:2], 2'b00};
  assign rvfi_mem_rmask = xw_mem_re ? rmask  : 4'd0;
  assign rvfi_mem_wmask = xw_mem_we ? be_win[3:0] : 4'd0;
  assign rvfi_mem_rdata = dmem_rdata;
  assign rvfi_mem_wdata = st_win[31:0];
`endif
endmodule
