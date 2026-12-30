// Random programs. Straight code, branches, loops, calls, self-modified code, divides behind stalls, CSR
// accesses, traps, interrupts, and with U: user-mode sections, MPRV, TW, PMP and Smepmp rules.
// x1..x4, x8, x9 are kept for addresses and counters, x30, x31 for the trap handler.
#pragma once
#include <cstdint>
#include <cstdlib>
#include <random>
#include <vector>
typedef uint32_t u32; typedef int32_t s32;
struct Feat { bool a = 1, zb = 1, zicond = 1, zcb = 1, csr = 1, u = 0, pmp = 0; std::vector<u32> rcsr, wcsr; };
struct Gen {
  std::mt19937 g; uint8_t *m; u32 pc = 0; const Feat &F; bool um = false; int npmp = 8;
  Gen(u32 s, uint8_t *mm, const Feat &f) : g(s), m(mm), F(f) {}
  u32 R(u32 n) { return g() % n; }
  void h(u32 v) { m[pc] = v; m[pc + 1] = v >> 8; pc += 2; }
  void w(u32 v) { h(v & 65535); h(v >> 16); }
  u32 rd() { u32 r; do r = R(4) ? 5 + R(14) : R(30); while (r == 1 || r == 2 || r == 3 || r == 4 || r == 8 || r == 9); return r; }
  u32 rs() { return R(3) ? 5 + R(14) : R(32); }
  static u32 I(s32 im, u32 a, u32 f, u32 d, u32 o) { return (u32)im << 20 | a << 15 | f << 12 | d << 7 | o; }
  static u32 Bt(s32 o, u32 a, u32 b, u32 f) { u32 u = o; return ((u >> 12) & 1) << 31 | ((u >> 5) & 63) << 25 | b << 20 | a << 15 | f << 12 | ((u >> 1) & 15) << 8 | ((u >> 11) & 1) << 7 | 0x63; }
  static u32 Jt(s32 o, u32 d) { u32 u = o; return ((u >> 20) & 1) << 31 | ((u >> 1) & 0x3ff) << 21 | ((u >> 11) & 1) << 20 | ((u >> 12) & 255) << 12 | d << 7 | 0x6f; }
  static u32 Sw(s32 im, u32 r2, u32 a, u32 f) { u32 u = im; return ((u >> 5) & 127) << 25 | r2 << 20 | a << 15 | f << 12 | (u & 31) << 7 | 0x23; }
  static u32 Cs(u32 c, u32 f, u32 r1, u32 d) { return c << 20 | r1 << 15 | f << 12 | d << 7 | 0x73; }
  void li(u32 r, u32 v) { w(((v + 0x800) & ~0xfffu) | r << 7 | 0x37); w(I((s32)(v << 20) >> 20, r, 0, r, 0x13)); }
  void c16(u32 v) { h(v); h(1); }                       // a compressed instruction that may trap: the handler skips 4 bytes
  void simple() {
    switch (R(22)) {
    case 0: case 1: case 2: { static const u32 f7s[] = {0, 0x20, 1, 1, 1}; u32 f7 = f7s[R(5)], f3 = f7 == 0x20 ? (R(2) ? 0 : 5) : R(8); w(f7 << 25 | rs() << 20 | rs() << 15 | f3 << 12 | rd() << 7 | 0x33); break; }
    case 3: { static const u32 f7s[] = {5, 5, 0x10, 0x30, 0x14, 0x24, 0x34, 7, 4, 0x20, 0x20, 0x20}; w(f7s[R(12)] << 25 | rs() << 20 | rs() << 15 | R(8) << 12 | rd() << 7 | 0x33); break; }   // Zb*, Zicond and undefined ones
    case 4: case 5: { static const u32 f3s[] = {0, 2, 3, 4, 6, 7}; w(I(R(4096), rs(), f3s[R(6)], rd(), 0x13)); break; }
    case 6: { static const u32 a[] = {0, 0x20, 0x30, 0x14, 0x24, 0x34, 5}; u32 k = R(7), sh = k == 2 && R(2) ? R(6) : k == 3 && R(2) ? 7 : k == 5 && R(3) == 0 ? 24 : R(32); w(a[k] << 25 | sh << 20 | rs() << 15 | (R(2) ? 1 : 5) << 12 | rd() << 7 | 0x13); break; }
    case 7: case 8: case 9: { static const u32 f3s[] = {0, 1, 2, 2, 4, 5}; w(I(R(64), R(4) ? 8 : 9, f3s[R(6)], rd(), 3)); break; }
    case 10: case 11: w(Sw(R(64), rs(), R(4) ? 8 : 9, R(3))); break;
    case 12: if (F.a) { static const u32 f5[] = {1, 0, 4, 12, 8, 16, 20, 24, 28, 2, 3, 3}; u32 f = f5[R(12)]; w(f << 27 | R(4) << 25 | (f == 2 ? 0 : rs()) << 20 | (R(5) ? 8 : 9) << 15 | 2 << 12 | rd() << 7 | 0x2f); } break;
    case 13: w((g() & ~0xfffu) | rd() << 7 | (R(2) ? 0x37 : 0x17)); break;
    case 14: { u32 r = rd(); if (!r) r = 5; h(1 | r << 7 | R(2) << 14 | R(32) << 2 | R(2) << 12); break; }
    case 15: { u32 r = rd(), q = 5 + R(14); if (!r) r = 6; h(2 | 4 << 13 | R(2) << 12 | r << 7 | q << 2); break; }
    case 16: { u32 r = 2 + R(6); h(1 | 4 << 13 | 3 << 10 | r << 7 | R(4) << 5 | (2 + R(6)) << 2); break; }
    case 17: { u32 k = R(4), im = (R(2) << 5) | (R(8) << 10) | (R(2) << 6); if (k == 0) c16(0 | 2 << 13 | im | (2 + R(6)) << 2); else if (k == 1) c16(0 | 6 << 13 | im | R(8) << 2); else if (k == 2) c16(2 | 2 << 13 | (10 + R(6)) << 7 | (R(32) << 2 & 0x7c) | R(2) << 12); else c16(2 | 6 << 13 | R(64) << 7 | rs() << 2); break; }
    case 18: { u32 r = 2 + R(6); h(1 | 4 << 13 | R(3) << 10 | r << 7 | (1 + R(31)) << 2); break; }
    case 19: { u32 q = R(3) ? 5 + R(13) : 0; if (q == 8 || q == 9) q += 2; h(2 | q << 7 | R(32) << 2); break; }                       // c.slli, hints
    case 20: if (F.zcb) { u32 k = R(6), r = 2 + R(6), q = R(8), im = R(4) << 5;                          // Zcb
        if (k == 0) c16(0x8000 | im | r << 2); else if (k == 1) c16(0x8400 | im | r << 2); else if (k == 2) c16(0x8800 | im | q << 2);
        else if (k == 3) c16(0x8C00 | (im & 0x20) | q << 2); else if (k == 4) c16(0x9C41 | r << 7 | q << 2); else c16(0x9C61 | r << 7 | R(8) << 2); } break;
    case 21: { u32 k = R(10); if (k > 7) undef(); else if (k == 0) c16(0x9002); else if (k == 1) c16(0); else if (k == 2) w(0xffffffff); else if (k == 3) w(R(2) ? 0x0000100f : 0x0ff0000f); else if (k == 4) w(0x73); else if (k == 5) w(0x00100073); else if (k == 6) w(g() | 3); else w(I(R(4096), rs(), 3 + 3 * R(2), rd(), 3)); if (k == 6) fixrandom(); break; }
    }
  }
  // Codes that resemble a defined instruction: ECALL, EBREAK, xRET, WFI with rd or rs1 not zero, SYSTEM with
  // funct3 = 100, MISC-MEM with funct3 above 1. All are illegal instructions.
  void undef() { static const u32 f12[] = {0, 1, 0x302, 0x105, 0x002, 0x102}; u32 k = R(4), d = R(2) ? rd() : 0, a = R(2) ? R(32) : 0; if (k < 2 && !d && !a) a = 1 + R(31);
    if (k < 2) w(f12[R(6)] << 20 | a << 15 | d << 7 | 0x73); else if (k == 2) w(Cs(F.rcsr.empty() ? 0x340 : F.rcsr[R(F.rcsr.size())], 4, a, d)); else w(I(R(4096), a, 2 + R(6), d, 0x0f)); }
  // a random word must not write a register that is kept or jump away
  void fixrandom() { u32 a = pc - 4; u32 op[] = {0x0B, 0x07, 0x27, 0x43, 0x47, 0x4B, 0x4F, 0x53, 0x57, 0x5B, 0x1B, 0x3B, 0x1F, 0x3F, 0x5F, 0x7F}; m[a] = op[R(16)] | (m[a] & 0x80); }
  void divide() { u32 a = rs(), b = rs(); switch (R(6)) { case 0: case 1: b = 0; break; case 2: a = 0; break; case 3: b = a; break; default: break; } w(1u << 25 | b << 20 | a << 15 | (4 + R(4)) << 12 | rd() << 7 | 0x33); }
  void divmix() { u32 k = R(6); if (R(2)) h(1); if (k < 3 && F.a) { static const u32 f5[] = {1, 0, 4, 12, 8, 16, 20, 24, 28, 2, 3}; u32 f = f5[R(11)]; w(f << 27 | (f == 2 ? 0 : rs()) << 20 | 8 << 15 | 2 << 12 | (R(2) ? 0 : rd()) << 7 | 0x2f); }
    else if (k == 3) w(I(4 * R(12) + 1 + R(3), 8, 2, rd(), 3)); else if (k == 4) w(Sw(4 * R(12) + 1 + R(3), rs(), 8, 2)); else h(1);
    divide(); if (R(4) == 0) simple(); divide(); if (R(3) == 0) divide(); }
  void lrsc() { if (!F.a) return; u32 a = R(6) ? 8 : 9; w(2u << 27 | a << 15 | 2 << 12 | rd() << 7 | 0x2f); u32 n = R(4) ? R(3) : 0; for (u32 i = 0; i < n; i++) simple(); w(3u << 27 | rs() << 20 | (R(8) ? a : 9) << 15 | 2 << 12 | rd() << 7 | 0x2f); }
  void branch() { u32 at = pc; bool c = R(3) == 0; if (c) h(0); else w(0); u32 n = R(6); for (u32 i = 0; i < n; i++) simple(); s32 o = pc - at; u32 save = pc; pc = at; static const u32 f[] = {0, 1, 4, 5, 6, 7};
    if (c) { u32 u = o; h(1 | (6 + R(2)) << 13 | ((u >> 8) & 1) << 12 | ((u >> 3) & 3) << 10 | (2 + R(6)) << 7 | ((u >> 6) & 3) << 5 | ((u >> 1) & 3) << 3 | ((u >> 5) & 1) << 2); } else w(Bt(o, rs(), rs(), f[R(6)])); pc = save; }
  void loop() { w(I(1 + R(9), 0, 0, 4, 0x13)); if (R(2)) h(1); u32 top = pc, n = 1 + R(6); for (u32 i = 0; i < n; i++) simple(); w(I(-1, 4, 0, 4, 0x13)); w(Bt((s32)top - (s32)pc, 4, 0, 1)); }
  void call() { u32 a = pc; w(0); u32 b = pc; w(0); u32 f = pc, n = R(4); for (u32 i = 0; i < n; i++) simple(); if (R(2)) h(0x8082); else w(0x00008067); u32 e = pc; pc = a; w(Jt(f - a, 1)); pc = b; w(Jt(e - b, 0)); pc = e; }
  void indirect() { u32 a = pc; w(0x17 | 3 << 7); w(0); u32 n = R(3); for (u32 i = 0; i < n; i++) simple(); u32 s = pc; pc = a + 4; w(I(s - a, 3, 0, R(2) ? 1 : 0, 0x67)); pc = s; }
  void selfmod() { if (pc & 2) h(1); u32 a = pc; w(0x17 | 3 << 7); u32 ni = I(R(2048), 5 + R(14), 0, rd(), 0x13); li(4, ni); u32 s = pc; w(0); w(0x100f); u32 t = pc; w(R(2) ? Bt(8, 0, 0, 0) : I(1, 5, 0, 5, 0x13)); w(I(1, 6, 0, 6, 0x13)); u32 e = pc; pc = s; w(Sw(t - a, 4, 3, 2)); pc = e; }
  void csr_any() { if (!F.csr) return;
    u32 k = R(10), f = 1 + R(3) + 4 * R(2);
    if (k < 4 || um) w(Cs(F.rcsr[R(F.rcsr.size())], 2, 0, rd()));                          // read
    else if (k < 7) w(Cs(F.wcsr[R(F.wcsr.size())], f, rs(), rd()));                         // write
    else if (k == 7) w(Cs(0x304, 1 + R(3), rs(), rd()));                                    // mie
    else if (k == 8) { u32 b = R(2) ? 8 : (R(2) << 3 | R(2) << 7 | R(4) << 11 | (R(4) == 0) << 17 | (R(4) == 0) << 21); li(5, b); w(Cs(0x300, 1 + R(3), 5, rd())); }
    else w(Cs(R(4096), 2, 0, rd()), true); }
  void w(u32 v, bool) { u32 a = v >> 20; for (u32 x : F.rcsr) if (x == a) { w(v); return; } w(Cs(0x340, 2, 0, 5)); }
  void li_pc(u32 r, u32 at) { w((at & 0) | r << 7 | 0x17); u32 base = pc - 4; w(I((s32)(at - base), r, 0, r, 0x13)); }   // within 2 KB
  void window() { w(Cs(0x300, 7, 8, 0)); if (R(2)) simple(); u32 k = R(3); if (k == 2) { li(5, 0x888); w(Cs(0x304, 3, 5, 6)); w(Cs(0x300, 6, 8, 0)); w(Cs(0x304, 2, 5, 0)); } else w(Cs(0x300, 6, 8, 0)); if (R(3) == 0) simple(); w(Cs(0x300, 7, 8, 0)); if (R(2)) w(Cs(0x300, 6, 8, 0)); }   // interrupts open for 1 or 2 instructions, by mstatus or mie
  void xret() {   // mret to a point a few instructions ahead, to M or (with U) to a user section that ends in ECALL
    bool u = F.u && R(4); u32 a = pc, room = 14 * 4, oddb = R(2); pc += room; u32 body0 = pc; if (oddb) h(1); u32 body = pc; (void)body0;
    um = u; u32 n = 1 + R(u ? 12 : 3); for (u32 i = 0; i < n; i++) { if (u) { u32 k = R(12); if (k < 7) simple(); else if (k < 9) branch(); else if (k == 9) csr_any(); else if (k == 10) loop(); else w(R(2) ? 0x10500073 : R(2) ? 0x30200073 : 0x100f); } else simple(); } um = false;
    if (u) w(0x73); u32 e = pc; pc = a;
    w(Cs(0x300, 7, 8, 0));   // no interrupt between writing mepc and MRET: it would return to the MRET itself
    li_pc(6, e); w(Cs(0x340, 1, 6, 0)); li_pc(6, body); w(Cs(0x341, 1, 6, 0)); li(5, 0x1800); w(Cs(0x300, u ? 3 : 2, 5, 0)); w(I(0x80, 0, 0, 5, 0x13)); w(Cs(0x300, R(4) ? 2 : 3, 5, 0)); w(0x30200073); pc = e; }
  // An access that spans two words, or an instruction that does, directly after the CSR write that changes what the
  // PMP allows for one of the words: pmpcfg, pmpaddr, mstatus.MPRV, mseccfg. Rules get tighter and looser.
  void cross() { u32 o = 4 * R(12) + (R(3) ? 2 : R(2) ? 1 : 3); if (R(2)) w(I(o, 8, (o & 3) == 3 && R(3) == 0 ? 1 + 4 * R(2) : 2, rd(), 3)); else w(Sw(o, rs(), 8, (o & 3) == 3 && R(3) == 0 ? 1 : 2)); }
  void cross_at(u32 o) { u32 q = o + 1 + R(3); if (R(2)) w(I(q, 8, 2, rd(), 3)); else w(Sw(q, rs(), 8, 2)); }
  void pmphaz() { u32 i = 1 + R(6), sh = 8 * (i & 3), cf = 0x3A0 + (i >> 2), o = 4 * R(12), c0 = R(8) | 0x10, c1 = R(8) | (R(4) ? 0x10 : 0), k = R(5);
    if (k < 3) { w(Cs(cf, 3, 0, 0)); li(6, 0xffu << sh); w(Cs(cf, 3, 6, 0)); w(I(o + 4 * R(2), 8, 0, 5, 0x13)); w(0x00200013 | 5 << 15 | 5 << 7 | 5 << 12); w(Cs(0x3B0 + i, 1, 5, 0)); li(5, c0 << sh); w(Cs(cf, 2, 5, 0));   // entry i: one word of the access
      li(5, 0x21800); li(6, 0x20000); li(4, (c0 ^ c1) << sh); w(Cs(0x300, 3, 5, 0));                                     // MPP = U, MPRV = 0
      if (k == 0) { w(Cs(0x300, 2, 6, 0)); if (R(3) == 0) h(1); w(Cs(cf, R(2) ? 2 : 3, 4, 0)); cross_at(o); w(Cs(cf, R(2) ? 2 : 3, 4, 0)); cross_at(o); w(Cs(0x300, 3, 6, 0)); }
      else if (k == 1) { if (R(3) == 0) h(1); w(Cs(0x300, 2, 6, 0)); cross_at(o); w(Cs(0x300, 3, 6, 0)); cross_at(o); }
      else { w(Cs(0x300, 2, 6, 0)); w(I(1 + R(2), 0, 0, 5, 0x13)); w(Cs(0x3B0 + i, R(2) ? 2 : 3, 5, 0)); cross_at(o); w(Cs(0x300, 3, 6, 0)); } }
    else if (k == 3) { // the instruction after the write spans two words; one of them loses X. Every later pass faults here and goes on behind it.
      if (R(3)) { if (!(pc & 2)) h(1); } u32 at = pc; for (int n = 0; n < 11; n++) w(0x13); u32 csrat = pc; w(0x13); u32 vic = pc; w(I(1 + R(99), 5, 0, 7, 0x13)); u32 bad = ((vic & ~3u) + 4 * R(2)); while (pc < bad + 4 || (pc & 3)) h(1); h(1); h(1); u32 after = pc; pc = at;
      li_pc(6, after); w(Cs(0x340, 1, 6, 0)); li(5, bad >> 2); w(Cs(0x3B0 + i, 1, 5, 0)); li(5, (0x90u | R(4)) << sh); while (pc < csrat) w(0x13); w(Cs(cf, 2, 5, 0)); pc = after; }
    else { li(5, R(4) == 0 ? 1 + R(2) : 4); w(Cs(0x747, 2 + (R(4) == 0), 5, 0)); cross(); } }
  void pmprule() { u32 i = R(6) ? 1 + R(6) : R(8); if ((int)i >= npmp) i = 1; u32 k = R(5), v;
    if (k < 3) { u32 b = 0x30000 + 4 * R(80); v = R(2) ? b >> 2 : ((b >> 2) & ~((1u << R(5)) - 1)) | ((1u << R(4)) - 1); } else if (k == 3) { v = (pc + 4 * R(200)) >> 2; if (R(2)) v = (v & ~7u) | (R(2) ? 3 : 1); } else v = g();
    li(5, v); w(Cs(0x3B0 + i, 1, 5, R(2) ? 0 : rd())); u32 c = R(32) | (R(9) == 0) << 7 | (R(8) == 0) * (R(4) << 5); li(5, c << (8 * (i & 3))); li(6, 0xffu << (8 * (i & 3)));
    if (R(12) == 0) w(Cs(0x3A0 + R(4), 1, 5, rd())); else { w(Cs(0x3A0 + (i >> 2), 3, 6, 0)); w(Cs(0x3A0 + (i >> 2), 2, 5, rd())); }
    if (R(3)) w(Cs(0x3A0 + (i >> 2), 2, 0, rd())); if (R(3)) w(Cs(0x3B0 + i, 2, 0, rd())); if (R(40) == 0) { w(Cs(0x747, 5 + R(3), 1u << R(3), rd())); w(Cs(0x747, 2, 0, rd())); } }
  void block() { u32 k = R(F.pmp ? 42 : 40);
    if (k < 17) simple(); else if (k < 21) branch(); else if (k < 23) loop(); else if (k < 25) call(); else if (k == 25) indirect(); else if (k == 26) selfmod(); else if (k < 29) divmix(); else if (k == 29) lrsc();
    else if (!F.csr) simple(); else if (k < 33) csr_any(); else if (k == 33) window(); else if (k == 34) w(0x30046073); else if (k == 35) w(0x10500073); else if (k < 38) xret(); else if (F.pmp) { if (R(2)) pmphaz(); else pmprule(); } else simple(); }
  // whole program: handler at 0x1C000, code from 0, data at 0x30000
  void program(u32 s) {
    if (F.csr) { pc = 0x1C000; w(Cs(0x342, 2, 0, 31)); u32 j0 = pc; w(0); w(I(8, 0, 0, 30, 0x13)); u32 j1 = pc; w(0); w(I(1, 0, 0, 30, 0x13)); u32 j2 = pc; w(0);
      w(Cs(0x341, 2, 0, 31)); w(I(4, 31, 0, 31, 0x13)); w(Cs(0x341, 1, 31, 0)); u32 out = pc; w(0x30200073); u32 rm = pc; w(Cs(0x340, 2, 0, 31)); w(Cs(0x341, 1, 31, 0)); li(30, 0x1800); w(Cs(0x300, 2, 30, 0)); w(0x30200073);
      pc = j0; w(Bt(out - j0, 31, 0, 4)); pc = j1; w(Bt(rm - j1, 31, 30, 0)); pc = j2; w(Bt(rm - j2, 31, 30, 0)); }
    for (u32 a = 0x30000; a < 0x30200; a++) m[a] = g();
    pc = 0; for (int r = 1; r < 32; r++) li(r, r == 2 ? 0x3F000 : r == 8 ? 0x30000 + 4 * R(64) : r == 9 ? 0x30000 + R(200) : R(3) ? g() : R(8) - 4);
    if (F.csr) { li(5, 0x1C000 + (s & 1)); w(Cs(0x305, 1, 5, 0)); if (s & 1) { u32 z = pc; /* vectored mode, if the core has it: entries 3, 7, 11 are inside the handler */ li(5, 0x1C000); w(Cs(0x305, 1, 5, 0)); (void)z; }
      li(5, 0x888); w(Cs(0x304, 1, 5, 0)); li(5, 0); w(Cs(0x340, 1, 5, 0)); }
    if (F.pmp && R(8)) { // code for U and M, all data; one program in three with machine-mode lockdown
      li(5, 0x3FFF); w(Cs(0x3B0, 1, 5, 0)); li(5, ~0u); if (npmp > 7) w(Cs(0x3B7, 1, 5, 0));
      if (npmp > 7) { li(5, 0x1F000000); w(Cs(0x3A1, 1, 5, 0)); }
      if (s % 3 == 0) { li(5, 0x9D); w(Cs(0x3A0, 1, 5, 0)); if (R(2)) { li(5, 7 & ~(R(2) << 1)); } else li(5, 5); /* RLB was locked by the rule above unless set first */ w(Cs(0x747, 1, 5, 0)); }
      else if (s % 3 == 1 && R(2)) { w(Cs(0x747, 5, 4, 0)); li(5, 0x9D); w(Cs(0x3A0, 1, 5, 0)); w(Cs(0x747, 5, 5, 0)); li(5, 0x9E); w(Cs(0x3A0, 1, 5, 0)); if (R(2)) w(Cs(0x747, 7, 4, 0)); }
      else { li(5, R(4) ? 0x1F : 0x9F); w(Cs(0x3A0, 1, 5, 0)); } }
    u32 top = pc; while (pc < 3000 + R(9000)) block(); if (pc & 2) h(1); w(Jt((s32)top - (s32)pc, 0)); }
};
