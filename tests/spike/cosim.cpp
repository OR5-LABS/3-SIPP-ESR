// Core against Spike, instruction by instruction. cosim <first seed> <seeds> <instructions per seed> [verbose]
// Every retired instruction: PC, encoding, destination register and value, memory writes, and before it the
// whole trap state: privilege, mstatus, mie, mtvec, mepc, mcause, mtval, mscratch, PMP and mseccfg.
// The memories are compared at the end of each program. Interrupts: the core chooses the instruction, Spike
// must agree that the interrupt is enabled, on the cause and on the return address (see also `immediate`).
// Every difference that is accepted is counted under its name in `ok` and printed at the end.
#include "Vdut.h"
#include "Vdut___024root.h"
#include "verilated.h"
#include "ref.h"
#include "gen.h"
#include "core.h"            // ISA string, features, accepted differences of this core
#include <cstdio>
#include <deque>
#include <map>
#include <string>
typedef uint64_t u64;
static std::map<std::string, u64> ok, seen;
struct Chk { const char *n; int csr; u32 d, r; };
int main(int ac, char **av) {
  int s0 = ac > 1 ? atoi(av[1]) : 1, cnt = ac > 2 ? atoi(av[2]) : 20, N = ac > 3 ? atoi(av[3]) : 10000; bool vb = ac > 4; const char *lim = getenv("IMMEDIATE"); bool strict = !lim || atoi(lim);
  u64 tot = 0, traps = 0, irqs = 0, low = 0, cyc = 0, late = 0; Feat F; core_features(F);
  for (int s = s0; s < s0 + cnt; s++) {
    static Ref *ref = nullptr; delete ref; ref = new Ref(core_isa(), CORE_PRIV, CORE_PMP); Ref &r = *ref; memset(r.mem, 0, MEMB); for (int i = 0; i < 32; i++) r.s()->XPR.write(i, 0);
    Gen g(s, r.mem, F); g.npmp = CORE_PMP; g.program(s);
    VerilatedContext cx; Vdut t{&cx}; auto &mem = t.rootp->dut__DOT__mem; for (u32 a = 0; a < MEMB; a += 4) mem[a / 4] = r.word(a);
    std::mt19937 q(s * 7 + 1); std::deque<Store> ds; int n = 0, idle = 0, run = 0, held[3] = {0, 0, 0}, pendn = 0; bool usei = CORE_IRQ && s % 4; u32 lastcsr = 0; bool evalnow = false, excl = false; std::deque<std::string> hist;
    t.rst = 1; t.irq = 0; t.clk = 0; t.eval();
    auto fail = [&](const std::string &w) { printf("DIFFERENCE seed %d instruction %d: %s\n", s, n, w.c_str()); for (auto &h : hist) printf("   %s\n", h.c_str());
      printf("   core  pc=%08x in=%08x we=%d x%d=%08x prv=%d mstatus=%08x mcause=%08x mepc=%08x mtval=%08x mie=%08x mtvec=%08x\n", t.rpc, t.rin, t.rwe, t.rrd, t.rval, t.c_prv, t.c_mstatus, t.c_mcause, t.c_mepc, t.c_mtval, t.c_mie, t.c_mtvec);
      printf("   spike pc=%08x prv=%d mstatus=%08x mcause=%08x mepc=%08x mtval=%08x mie=%08x mtvec=%08x\n", r.pc(), (int)r.s()->prv, r.csr(0x300), r.csr(0x342), r.csr(0x341), r.csr(0x343), r.csr(0x304), r.csr(0x305)); return 1; };
    char b[400];
    for (u64 c = 0; n < N; c++) {
      t.clk = 1; t.eval(); t.clk = 0; if (c == 4) t.rst = 0;
      if (usei && c > 300) for (int i = 0; i < 3; i++) { if (held[i] > 0) held[i]--; else if (q() % (s % 4 == 2 ? 60 : 300) == 0) held[i] = 1 + q() % (s % 4 == 3 ? 200 : 40); t.irq = (t.irq & ~(1 << i)) | (held[i] > 0) << i; }
      t.eval(); if (c < 5) continue; cyc++;
      if (t.wv) { u32 k = 0; for (int i = 0; i < 4; i++) if (t.wb >> i & 1) k |= 255u << (8 * i); ds.push_back({t.wa & (MEMB - 1), t.wd & k, k}); }
      if (!t.rv) { if (++idle > 400) return fail("the core stopped"); continue; }
      idle = 0;
      auto lines = [](u32 v) { return (v & 1) << 7 | (v >> 1 & 1) << 3 | (v >> 2 & 1) << 11; };
      // 1. the interrupt that the core took before this instruction
      if (CORE_CSR && lastcsr == 0x305 && t.c_mtvec != r.csr(0x305)) { const char *why = accept(0x305, t.c_mtvec, r.csr(0x305), lastcsr, r); if (why) { ok[why]++; r.s()->csrmap[0x305]->write(t.c_mtvec); } }   // the interrupt may use it at once
      bool nextirq = t.rirq; if (nextirq) sc_may_fail = true;
      if (nextirq) { r.s()->mip->backdoor_write_with_mask(0x888, lines(t.rimip)); u32 was = r.pc(); bool ret = r.step(); r.s()->mip->backdoor_write_with_mask(0x888, 0);
        if (ret || !(r.csr(0x342) >> 31) || r.csr(0x341) != was) return fail("the core took an interrupt that Spike does not take"); if (evalnow) seen["interrupt directly after the CSR write or xRET that enables or could enable it"]++; irqs++; seen["interrupt " + std::to_string(r.csr(0x342) & 31)]++; }
      else if (CORE_IRQ && n) { // an enabled interrupt that was not taken
        u32 en = lines(t.rhigh) & r.csr(0x304); bool gl = r.s()->prv < 3 || (r.csr(0x300) & 8);
        if (en && gl) { pendn += !excl; if (evalnow) { late++; if (strict) return fail("interrupt pending and enabled by the CSR write or xRET just executed, but the next instruction runs first"); } if (pendn > 8) return fail("an enabled interrupt is not taken"); } else pendn = 0; }
      if (nextirq) pendn = 0;
      // 2. trap state before this instruction
      if (CORE_CSR && n) { Chk k[] = {{"privilege", -1, t.c_prv, (u32)r.s()->prv}, {"mstatus", 0x300, t.c_mstatus, r.csr(0x300)}, {"mie", 0x304, t.c_mie, r.csr(0x304)}, {"mtvec", 0x305, t.c_mtvec, r.csr(0x305)}, {"mscratch", 0x340, t.c_mscratch, r.csr(0x340)}, {"mepc", 0x341, t.c_mepc, r.csr(0x341)}, {"mcause", 0x342, t.c_mcause, r.csr(0x342)}, {"mtval", 0x343, t.c_mtval, r.csr(0x343)}};
        for (auto &x : k) if (x.d != x.r) { const char *why = accept(x.csr, x.d, x.r, lastcsr, r); if (!why) { sprintf(b, "%s: core %08x, Spike %08x", x.n, x.d, x.r); return fail(b); } ok[why]++; if (r.s()->csrmap.count(x.csr)) r.s()->csrmap[x.csr]->write(x.d); if (r.csr(x.csr) != x.d) return fail(std::string("accepted value cannot be set in Spike: ") + x.n); }
        if (CORE_PMP) { if (t.c_mseccfg != r.csr(0x747)) { sprintf(b, "mseccfg: core %x, Spike %x", t.c_mseccfg, r.csr(0x747)); return fail(b); }
          for (int i = 0; i < 8; i++) { u32 dc = i < 2 * 4 ? (u32)(t.c_pmpcfg >> (8 * i)) & 255 : 0, rc = r.csr(0x3A0 + i / 4) >> (8 * (i & 3)) & 255; if (dc != rc) { sprintf(b, "pmp%dcfg: core %02x, Spike %02x", i, dc, rc); return fail(b); } if (t.c_pmpaddr[i] != r.csr(0x3B0 + i)) { sprintf(b, "pmpaddr%d: core %08x, Spike %08x", i, (u32)t.c_pmpaddr[i], r.csr(0x3B0 + i)); return fail(b); } } } }
      // 3. the instruction
      u32 pc = r.pc(), raw = r.word(pc); int prv = r.s()->prv; if (hist.size() > 7) hist.pop_front(); sprintf(b, "%08x: %08x prv %d", pc, raw, prv); hist.push_back(b); if (vb) puts(b);
      if (t.rpc != pc) return fail("PC");
      if ((raw & 3) == 3 && !t.rtrap && t.rin != raw) return fail("encoding");
      bool sc = (raw & 0xF800707F) == 0x1800202F;
      if (sc && !t.rtrap && sc_may_fail) { u32 a = r.s()->XPR[raw >> 15 & 31]; bool wrote = !ds.empty() && ds.front().a == (a & (MEMB - 1)) && ds.front().m == ~0u && ds.front().d == (u32)r.s()->XPR[raw >> 20 & 31];
        if ((t.rrd ? t.rval == 1 : !wrote) && r.p->get_mmu()->check_load_reservation(a, 4)) { ok["SC fails after another store, atomic, trap or xRET of this hart since LR (Zalrsc: SC may fail spuriously; not a constrained loop)"]++; r.p->get_mmu()->yield_load_reservation(); } }
      u32 before_csr = nextirq ? 0 : lastcsr; bool pmpw = CORE_PMP && (before_csr == 0x300 || before_csr == 0x747 || (before_csr >= 0x3A0 && before_csr < 0x3C0)); const char *pmpn = before_csr == 0x300 ? "mstatus" : before_csr == 0x747 ? "mseccfg" : before_csr < 0x3B0 ? "pmpcfg" : "pmpaddr";
      if (pmpw && (pc & 2) && (raw & 3) == 3) seen[std::string("instruction over two words directly after a write to ") + pmpn]++;
      u32 cn = 0; lastcsr = 0; bool xret = raw == 0x30200073 || raw == 0x10200073; if ((raw & 0x7f) == 0x73 && (raw >> 12 & 3)) cn = raw >> 20;
      if ((raw & 0x7f) == 0x2f) sc_may_fail = !sc && (raw >> 27) != 2;
      Ref::Snap before = r.snap(); bool ret = r.step(); u32 tc = r.csr(0x342), ta = r.csr(0x343); int wd = Ref::width(raw);
      if (pmpw && wd) { u32 da = !ret ? (tc == 5 || tc == 7 ? ta : 0) : !r.s()->log_mem_read.empty() ? (u32)std::get<0>(r.s()->log_mem_read[0]) : !r.s()->log_mem_write.empty() ? (u32)std::get<0>(r.s()->log_mem_write[0]) : 0;
        if ((da & 3) + wd > 4) seen[std::string("load or store over two words directly after a write to ") + pmpn + (ret ? "" : ", denied")]++; }
      if (CORE_PMP && !ret && (tc == 5 || tc == 7) && wd && (ta & 3) + wd > 4) { int d = r.denied(ta, tc == 7, before);
        if (!d) { ok["misaligned access over two PMP rules: each word is allowed, the core splits the access"]++; r.undo(before); ret = r.step_without_pmp(); }
        else if (!(d & 1)) { ok["misaligned access, second word denied: mtval is the address of that word"]++; r.s()->mtval->write((ta & ~3u) + 4); } }
      if (!ret && r.s()->prv == 3 && t.rtrap == 0) return fail("Spike traps, the core does not"); if (ret && t.rtrap) return fail("the core traps, Spike does not");
      if (ret && cn && ((raw >> 12 & 3) == 1 || (raw >> 15 & 31))) lastcsr = cn;
      evalnow = ret && (xret || (lastcsr >= 0x300 && lastcsr <= 0x306) || lastcsr == 0x344);
      excl = (raw & 0x707f) == 0x100f || (!strict && (raw & 0x7f) == 0x73);   // no interrupt directly after FENCE.I
      n++; tot++; low += prv < 3; if (!ret) { traps++; seen["cause " + std::to_string(r.csr(0x342))]++; if (++run > 300) break; } else run = 0;
      unsigned rd = 0; u32 v = 0; bool we = ret && r.reg(rd, v); if (we && rd == 0) we = false;
      if (we && cn && t.rwe && t.rrd == rd && t.rval != v) { const char *why = accept_read(cn, t.rval, v, t.rmip); if (why) { ok[why]++; v = t.rval; r.s()->XPR.write(rd, (s32)v); } }
      bool dwe = t.rwe && t.rrd; if (dwe != we || (we && (t.rrd != rd || t.rval != v))) { sprintf(b, "register: core we=%d x%d=%08x, Spike we=%d x%u=%08x", dwe, t.rrd, t.rval, we, rd, v); return fail(b); }
      std::vector<Store> st; if (ret) r.stores(st);
      for (auto &x : st) { if (ds.empty()) return fail("store missing"); Store y = ds.front(); ds.pop_front(); if (y.a != (x.a & (MEMB - 1)) || y.d != x.d || y.m != x.m) { sprintf(b, "store: core [%x]=%08x/%08x, Spike [%x]=%08x/%08x", y.a, y.d, y.m, x.a, x.d, x.m); return fail(b); } }
      if ((!st.empty() && !sc) || !ret || xret) sc_may_fail = true;
      if (ds.size() > 2) return fail("the core stored something that Spike does not store");
    }
    // memory at the end; the next instruction may have stored already
    for (u32 a = 0; a < MEMB; a += 4) if (mem[a / 4] != r.word(a)) { bool p = false; for (auto &x : ds) p |= x.a == a; if (t.wv && (t.wa & (MEMB - 1) & ~3u) == a) p = true; if (!p) { printf("DIFFERENCE seed %d: memory %05x core %08x Spike %08x\n", s, a, (u32)mem[a / 4], r.word(a)); return 1; } }
  }
  printf("OK seeds %d..%d: %lu instructions equal to Spike (%lu below M-mode), %lu traps, %lu interrupts, %lu cycles\n", s0, s0 + cnt - 1, tot, low, traps, irqs, cyc);
  for (auto &x : seen) printf("  %s: %lu\n", x.first.c_str(), x.second); for (auto &x : ok) printf("  accepted: %s: %lu\n", x.first.c_str(), x.second);
  if (late) printf("  not allowed, counted because of IMMEDIATE=0: enabled by a CSR write or xRET, but one more instruction runs before the interrupt: %lu\n", late); return 0;
}
