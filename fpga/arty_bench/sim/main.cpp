// Fast cycle-accurate run of arty_soc (no event timing, optimised).
#include "Varty_soc.h"
#include "verilated.h"
#include <cstdio>
int main(int argc, char **argv) {
  VerilatedContext c; c.commandArgs(argc, argv);
  Varty_soc t{&c};
  unsigned long n = 0, limit = 400000000UL;
  t.rst = 1;
  while (!t.done && n < limit) {
    t.clk = 1; t.eval(); t.clk = 0; t.eval();
    if (++n == 8) t.rst = 0;
  }
  printf("\n[TB] %s cycles=%lu result=%u\n", t.done ? "done" : "TIMEOUT", n, t.result);
  return t.done ? 0 : 1;
}
