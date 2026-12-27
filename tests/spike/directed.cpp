// directed <program.bin> [irq lines, 0..7] [word addresses to print]: one program on the core and on Spike, interrupt lines constant after
// reset. Prints the four words at 0x30000 of both when the program has set the last one.
#include "Vdut.h"
#include "Vdut___024root.h"
#include "ref.h"
#include "gen.h"
#include "core.h"
int main(int c, char **v) {
  static Ref r(core_isa(), CORE_PRIV, CORE_PMP); memset(r.mem, 0, MEMB); FILE *f = fopen(v[1], "rb"); if (!f || !fread(r.mem, 1, MEMB, f)) return 2; int irq = c > 2 ? atoi(v[2]) : 1;
  VerilatedContext cx; Vdut t{&cx}; auto &m = t.rootp->dut__DOT__mem; for (u32 a = 0; a < MEMB; a += 4) m[a / 4] = r.word(a);
  t.rst = 1; t.irq = 0; long n = 0; for (; n < 3000000 && !m[0x3000C / 4]; n++) { t.clk = 0; t.eval(); t.clk = 1; t.eval(); if (n == 4) { t.rst = 0; t.irq = irq; } }
  r.s()->mip->backdoor_write_with_mask(0x888, (irq & 1) << 7 | (irq >> 1 & 1) << 3 | (irq >> 2 & 1) << 11); long k = 0; for (; k < 3000000 && !r.word(0x3000C); k++) r.step();
  if (getenv("CSRMAP")) { for (int a = 0; a < 4096; a++) { int d = m[(0x38000 + a) / 4] >> (8 * (a & 3)) & 255, x = r.mem[0x38000 + a]; if (d != x) printf("%03x core %s, Spike %s\n", a, d ? "illegal" : "exists", x ? "illegal" : "exists"); } return 0; }
  for (int w = 0; w < 2; w++) { printf("%s:", w ? "Spike" : "core "); for (int i = 0; i < 4; i++) printf(" %u", w ? r.word(0x30000 + 4 * i) : (u32)m[0xC000 + i]); for (int k = 3; k < c; k++) { u32 a = strtoul(v[k], 0, 16); printf("  [%x]=%08x", a, w ? r.word(a) : (u32)m[a / 4]); } puts(""); } }
