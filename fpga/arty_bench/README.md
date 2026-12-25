# 3-SIPP-ESR benchmarks on the Digilent Arty A7-100T

A minimal SoC (block RAM, cycle counter, UART) around the core in this repository.

```bash
./bench.sh                  # CoreMark: build, program, capture the report
./bench.sh -b dhrystone     # Dhrystone 2.1
./sim.sh coremark           # the same SoC and firmware in Verilator, no board needed
```

`bench.sh` needs Vivado on `PATH` and the board on USB. Results go to `results/`.
Firmware for 20 MHz is prebuilt in `prebuilt/`; rebuilding it (`sw/build_*.sh`) needs `riscv-none-elf-gcc`.

| Benchmark | Per MHz | At 20 MHz |
| :--- | :--- | :--- |
| **CoreMark 1.0** (1100 iterations) | **2.913 CoreMark/MHz** | 58.3 CoreMark |
| **Dhrystone 2.1** (500,000 runs, no inlining) | **1.659 DMIPS/MHz** | 33.2 DMIPS |

Toolchain: GCC 14.2.0.

- CoreMark: `-march=rv32imc_zicsr -mabi=ilp32 -O3 -funroll-all-loops -finline-limit=10000 --param max-inline-insns-auto=200 -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2`
- Dhrystone: `-march=rv32im_zicsr -mabi=ilp32 -O3 -fno-inline -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2`


CoreMark is (c) EEMBC; see [sw/coremark/LICENSE.md](sw/coremark/LICENSE.md). Its port is in `sw/coremark/barebones/`.
