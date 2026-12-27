// The reference: Spike as a library, one hart, 256 KB of memory that repeats over the address space
// (like the test bench of the core). One step is one instruction or one trap.
#pragma once
#include "config.h"
#include "cfg.h"
#include "processor.h"
#include "mmu.h"
#include "simif.h"
#include "csrs.h"
#include "encoding.h"
#include <cstring>
#include <iostream>
#include <memory>
static const uint32_t MEMB = 0x40000;
struct Store { uint32_t a, d, m; };                 // word address, data, bit mask
struct Ref : simif_t {
  uint8_t mem[MEMB]; cfg_t c; std::map<size_t, processor_t *> harts; std::unique_ptr<processor_t> p;
  char *addr_to_mem(reg_t a) override { return (char *)mem + (a & (MEMB - 1)); }
  bool mmio_load(reg_t, size_t, uint8_t *) override { return false; }
  bool mmio_store(reg_t, size_t, const uint8_t *) override { return false; }
  void proc_reset(unsigned) override {}
  const cfg_t &get_cfg() const override { return c; }
  const std::map<size_t, processor_t *> &get_harts() const override { return harts; }
  const char *get_symbol(uint64_t) override { return nullptr; }
  Ref(const char *isa, const char *priv, int pmp) {
    c.isa = isa; c.priv = priv; c.pmpregions = pmp; c.pmpgranularity = 4; c.trigger_count = 0; c.wfi_as_nop = true; c.hartids = {0};
    p.reset(new processor_t(isa, priv, &c, this, 0, false, fopen("/dev/null", "w"), std::cerr)); harts[0] = p.get();
    p->enable_log_commits(); p->reset(); p->get_state()->pc = 0;
    // Spike opens PMP entry 0 at reset for software without PMP support; the hart itself resets to A = 0, L = 0
    if (pmp) { p->get_state()->csrmap[CSR_PMPCFG0]->write(0); p->get_state()->csrmap[CSR_PMPADDR0]->write(0); }
  }
  state_t *s() { return p->get_state(); }
  uint32_t pc() { return s()->pc; }
  uint32_t csr(int n) { return s()->csrmap.count(n) ? (uint32_t)s()->csrmap[n]->read() : 0; }
  bool has(int n) { return s()->csrmap.count(n); }
  uint32_t word(uint32_t a) { uint32_t v = 0; for (int i = 0; i < 4; i++) v |= (uint32_t)mem[(a + i) & (MEMB - 1)] << (8 * i); return v; }
  // true: an instruction retired; false: it trapped (or an interrupt was taken)
  bool step() {
    s()->log_reg_write.clear(); s()->log_mem_write.clear(); s()->log_mem_read.clear();
    uint64_t before = s()->minstret->read(); pend = before; p->step(1); return s()->minstret->read() != before || wrote_instret();
  }
  // Load or store that spans two words: a core may split it, and the PMP then judges each word (privileged spec,
  // PMP: misaligned accesses may be decomposed into several memory operations). Spike judges it as one.
  // Both words with Spike's own PMP check: bit 0, bit 1 = first, second word denied.
  struct Snap { reg_t pc, prv, mstatus, mepc, mcause, mtval; };
  Snap snap() { return {s()->pc, s()->prv, s()->mstatus->read(), s()->mepc->read(), s()->mcause->read(), s()->mtval->read()}; }
  static int width(uint32_t i) { unsigned f = i >> 13 & 7, f3 = i >> 12 & 3; if ((i & 3) == 3) return (i & 0x7f) == 3 || (i & 0x7f) == 0x23 ? 1 << f3 : 0;
    if ((i & 3) == 0) return f == 2 || f == 6 ? 4 : f == 4 ? ((i >> 10 & 7) & 1 ? 2 : 1) : 0; return (i & 3) == 2 && (f == 2 || f == 6) ? 4 : 0; }
  int denied(uint32_t a, bool store, const Snap &b) { reg_t mode = (b.mstatus & MSTATUS_MPRV) ? get_field(b.mstatus, MSTATUS_MPP) : b.prv; int d = 0;
    for (int i = 0; i < 2; i++) if (!p->get_mmu()->pmp_ok((uint32_t)((a & ~3u) + 4 * i), 4, store ? STORE : LOAD, mode, false)) d |= 1 << i; return d; }
  void undo(const Snap &b) { s()->pc = b.pc; p->set_privilege(b.prv, false); s()->mstatus->write(b.mstatus); s()->mepc->write(b.mepc); s()->mcause->write(b.mcause); s()->mtval->write(b.mtval); }
  bool step_without_pmp() { auto n = p->n_pmp; p->n_pmp = 0; p->get_mmu()->flush_tlb(); bool r = step(); p->n_pmp = n; p->get_mmu()->flush_tlb(); return r; }
  uint64_t pend;
  bool wrote_instret() { return s()->log_reg_write.count((CSR_MINSTRET << 4) | 4) || s()->log_reg_write.count((CSR_MINSTRETH << 4) | 4); }
  bool reg(unsigned &rd, uint32_t &v) { for (auto &e : s()->log_reg_write) if ((e.first & 15) == 0 && (e.first >> 4)) { rd = e.first >> 4; v = e.second.v[0]; return true; } return false; }
  void stores(std::vector<Store> &o) {
    for (auto &t : s()->log_mem_write) { uint32_t a = std::get<0>(t); uint64_t d = std::get<1>(t); int n = std::get<2>(t); uint32_t w0 = a & ~3u, dd[2] = {0, 0}, k[2] = {0, 0};
      for (int i = 0; i < n; i++) { uint32_t b = a + i; int w = (b & ~3u) != w0, sh = 8 * (b & 3); dd[w] |= (uint32_t)((d >> (8 * i)) & 255) << sh; k[w] |= 255u << sh; }
      o.push_back({w0, dd[0], k[0]}); if (k[1]) o.push_back({w0 + 4, dd[1], k[1]}); } }
};
