# 3-SIPP-ESR benchmarks on the Digilent Arty A7-100T

A minimal SoC (rising-edge block RAM, cycle counter, UART) around the core in this
repository, with the unmodified EEMBC CoreMark sources and Dhrystone 2.1.

```bash
bash bench.sh -f 105                      # CoreMark: build, program, capture the report
bash bench.sh -f 105 -b dhrystone         # Dhrystone 2.1
bash bench.sh -f 105 -a rv32imc_zicsr     # another ISA string
bash sw/build.sh coremark -n 10 -o /tmp/cm.mem && bash sim.sh /tmp/cm.mem   # Verilator, no board
```

`bench.sh` needs Vivado and `riscv-none-elf-gcc` (xPack 14.2.0 for the published
figures) on `PATH` and the board on USB. It stops without a bitstream if timing is not
met. `-f` takes 40 to 120 MHz in 5 MHz steps; without it the clock is 80 MHz.

Published board results:

| Configuration | Clock | RTL commit |
| :--- | :---: | :---: |
| Default | 105 MHz | `579c33a` |
| Compact | 110 MHz | `579c33a` |

`bench.sh` builds the default configuration. For the compact one, pass these parameters to `scripts/build.tcl`:
`SECURE=1 LOAD_STALL=1 ZB=0 DEBUG=0 TRIGGERS=0 HPM=0 NPMP=0 FAST_DIV=1 SMALL=1 BTB_TGTW=19 BTB_TAGW=11`.

CoreMark is (c) EEMBC; see [sw/coremark/LICENSE.md](sw/coremark/LICENSE.md). The port is
in `sw/coremark/port/`; `sw/build.sh` checks the other files against `coremark.md5`.
