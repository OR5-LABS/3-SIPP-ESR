# 3-SIPP-ESR benchmarks on the Digilent Arty A7-100T

A minimal SoC (rising-edge block RAM, cycle counter, UART) around the core in this
repository, with the unmodified EEMBC CoreMark sources and Dhrystone 2.1.

```bash
bash bench.sh                             # CoreMark: build, program, capture the report
bash bench.sh -b dhrystone                # Dhrystone 2.1
bash bench.sh -f 90 -a rv32imc_zicsr      # another clock (5 MHz steps) or ISA string
bash sw/build.sh coremark -n 10 -o /tmp/cm.mem && bash sim.sh /tmp/cm.mem   # Verilator, no board
```

`bench.sh` needs Vivado and `riscv-none-elf-gcc` (xPack 14.2.0 for the published
figures) on `PATH` and the board on USB. It stops without a bitstream if timing is not
met. Results go to `results/`.

No board score has been recorded for the synchronous-memory pipeline yet. The
2.913 CoreMark/MHz and 1.659 DMIPS/MHz at 20 MHz in the top-level README belong to the
revision before it.

CoreMark is (c) EEMBC; see [sw/coremark/LICENSE.md](sw/coremark/LICENSE.md). The port is
in `sw/coremark/port/`; `sw/build.sh` checks the other files against `coremark.md5`.
