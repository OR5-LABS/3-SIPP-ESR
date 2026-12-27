// 3-SIPP-ESR with memories; every architectural state that the comparison needs is an output.
module dut #(parameter bit SECURE = 0, LOAD_STALL = 1, ZB = 1, DEBUG = 1, TRIGGERS = 1, HPM = 1, FAST_DIV = 1, SMALL = 0,
             parameter int NPMP = 8, BTB_TGTW = 31, BTB_TAGW = 11) (
  input wire clk, rst, input wire [2:0] irq,      // external, software, timer
  output wire rv, output wire [31:0] rpc, rin, output wire rwe, output wire [4:0] rrd, output wire [31:0] rval,
  output logic rtrap, rirq, output logic [2:0] rmip, rimip, rhigh,   // it trapped; an interrupt was taken before it; lines: seen by it, at the interrupt, high all the time
  output logic wv, output logic [31:0] wa, wd, output logic [3:0] wb,
  output wire [1:0] c_prv, output wire [31:0] c_mstatus, c_mie, c_mtvec, c_mscratch, c_mepc, c_mcause, c_mtval,
  output wire [2:0] c_mseccfg, output wire [63:0] c_pmpcfg, output wire [31:0] c_pmpaddr [0:7]);
  wire [31:0] ia, da, dw; wire dre, dwe, ien; wire [3:0] dbe; logic [31:0] ir, dr;
  logic [2:0] irq_d, high; wire go = c.x_commit && !c.mem_beat_stall;
  logic [31:0] mem [0:65535] /*verilator public_flat_rw*/;
  always_ff @(posedge clk) begin
    if (ien) ir <= mem[ia[17:2]];
    dr <= dre ? mem[da[17:2]] : 32'hDEAD_BEEF;        // garbage unless requested
    if (dwe && !rst) for (int i = 0; i < 4; i++) if (dbe[i]) mem[da[17:2]][8*i +: 8] <= dw[8*i +: 8];
    wv <= dwe && !rst; wa <= da; wd <= dw; wb <= dbe;
    if (!c.mem_beat_stall) begin rtrap <= c.ex_trap; rmip <= irq; end
    // an interrupt replaces the instruction in X; the next one that retires is the first of the handler
    irq_d <= irq;                                     // the lines that the registered request was made from
    if (c.take_irq) begin rirq <= 1'b1; rimip <= irq_d; end else if (rv || rst) rirq <= 1'b0;
    // lines that were high in every cycle since the instruction before this one left X
    high <= go ? irq : high & irq; if (go) rhigh <= high & irq;
  end
  three_sipp_es_core #(.SECURE(SECURE), .LOAD_STALL(LOAD_STALL), .ZB(ZB), .DEBUG(DEBUG), .TRIGGERS(TRIGGERS), .HPM(HPM), .FAST_DIV(FAST_DIV),
    .NPMP(NPMP), .BTB_TGTW(BTB_TGTW), .BTB_TAGW(BTB_TAGW), .SMALL(SMALL)) c (.clk, .rst, .imem_addr(ia), .imem_en(ien), .imem_rdata(ir),
    .dmem_addr(da), .dmem_re(dre), .dmem_we(dwe), .dmem_be(dbe), .dmem_wdata(dw), .dmem_rdata(dr), .irq_timer(irq[0]), .irq_soft(irq[1]), .irq_ext(irq[2]),
    .retire_valid(rv), .retire_pc(rpc), .retire_instr(rin), .retire_rd_we(rwe), .retire_rd(rrd), .retire_rd_val(rval),
    .dbg_haltreq(1'b0), .dbg_resumereq(1'b0), .dbg_halted(), .dbg_ar_valid(1'b0), .dbg_ar_write(1'b0), .dbg_ar_csr(1'b0),
    .dbg_ar_regno(12'd0), .dbg_ar_wdata(32'd0), .dbg_ar_rdata(), .dbg_ar_done());
  // The CSR file changes in the first W cycle of an instruction. An access of two beats retires later, so the
  // state before the instruction is taken in its first W cycle and kept.
  typedef struct packed { logic [1:0] prv; logic [31:0] mstatus, mie, mtvec, mscratch, mepc, mcause, mtval; logic [2:0] mseccfg; logic [63:0] cfg; logic [255:0] adr; } st_t;
  st_t live, kept, now; logic first;
  always_comb begin
    live.prv = c.u_csr.priv; live.mie = c.u_csr.mie; live.mtvec = c.u_csr.mtvec; live.mscratch = c.u_csr.mscratch;
    live.mstatus = SECURE ? c.u_csr.mstatus : {c.u_csr.mstatus[31:13], 2'b11, c.u_csr.mstatus[10:0]};   // as software reads it
    live.mepc = c.u_csr.mepc; live.mcause = c.u_csr.mcause; live.mtval = c.u_csr.mtval;
    live.mseccfg = c.u_csr.mseccfg; live.cfg = c.u_csr.pmpcfg_r[63:0]; live.adr = c.u_csr.pmpaddr_r[255:0];
    now = first ? live : kept;
  end
  always_ff @(posedge clk) begin first <= !c.mem_beat_stall; kept <= now; end
  assign {c_prv, c_mstatus, c_mie, c_mtvec, c_mscratch, c_mepc, c_mcause, c_mtval, c_mseccfg, c_pmpcfg} = now[$bits(st_t)-1:256];
  for (genvar i = 0; i < 8; i++) assign c_pmpaddr[i] = now.adr[32*i +: 32];
endmodule
