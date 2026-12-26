<div align="center">

# 3-SIPP-ESR

<p align="center">
  <img src="https://img.shields.io/badge/ISA-RV32IMACB-green" alt="ISA"/>
  <img src="https://img.shields.io/badge/Extensions-Zcb_Zbc_Zicsr-blue" alt="Extensions"/>
  <img src="https://img.shields.io/badge/Architecture-3--Stage%20Pipelined-blue" alt="Architecture"/>
  <img src="https://img.shields.io/badge/License-MIT-green" alt="License"/>
  <a href="https://www.linkedin.com/company/open-risc-v/"><img src="https://img.shields.io/badge/LinkedIn-Follow-0077B5" alt="LinkedIn Follow"/></a>
  <a href="https://or5.org"><img src="https://img.shields.io/badge/Visit-or5.org-brightgreen?logo=google-chrome" alt="Visit or5.org"/></a>
</p>

</div>

A compact **RV32IMACB** core written in SystemVerilog. Built around a 3-stage in-order pipeline with a synchronous-read (block RAM) memory interface, a 256-entry gshare branch predictor with 128-entry BTB, hardware misaligned memory support, Smepmp security, dual hardware watchpoint triggers (`Sdtrig`), and a FreeRTOS port, it targets real-time embedded systems and IoT edge platforms.

![diagram](diagram.svg)

---

## Overview

| | |
| :--- | :--- |
| **ISA** | `RV32IMACB_Zicsr_Zcb_Zbc_Zifencei` |
| **Pipeline** | 3-stage in-order (`Fetch` → `Decode-Execute` → `Memory-Writeback`) |
| **Branch Prediction** | 256-entry gshare + 128-entry BTB + Return Address Stack (RAS) |
| **Forwarding & Hazards**| WB→EX forwarding of ALU results; a load, atomic or multiply used by the very next instruction costs one stall cycle |
| **Security & Privilege**| Machine mode; the `SECURE` build adds User mode and an 8-region PMP with Smepmp |
| **Hardware Triggers** | Dual hardware breakpoint/watchpoint triggers (`Sdtrig`, `mcontrol6`) |
| **Bus Interfaces** | Native synchronous memory ports (no wait states); standalone AXI4-Lite master bridge, not connected to the core |
| **Debug** | RISC-V External Debug via JTAG (debug spec 0.13, DTM + DM) |
| **RTOS Support** | FreeRTOS port, tested in simulation |
| **Target FPGA** | AMD Xilinx Artix-7 100T (Digilent Arty A7) |


---

## Features

- **Synchronous Memory Interface:** The address is presented one clock before the data, so instruction and data memories are ordinary rising-edge block RAM (or SRAM macros) with no wait states and no half-cycle paths.
- **Few Stalls:** A load, atomic or multiply costs one extra cycle only when the next instruction uses its result. Divides take 4 to 35 cycles, misaligned accesses one extra beat, atomic read-modify-writes two.
- **Comprehensive Standard Extensions:** Complete support for `M` (hardware multiply/divide), `A` (atomic memory operations), `C` (compressed), `B` (`Zba`/`Zbb`/`Zbs`), `Zbc`, `Zicond`, `Zcb`, and `Zifencei`.
- **Two-Tier Trust Model (`SECURE` Build):** Optional `SECURE` configuration adds Machine + User privilege rings, an 8-region PMP unit with Smepmp rules, and user-level trap delegation.
- **Hardware Breakpoint / Watchpoint Triggers:** Two `Sdtrig` (`mcontrol6`) triggers, each usable as an instruction-address breakpoint or a load/store address watchpoint (equal match), raising a breakpoint exception or entering Debug Mode.
- **Hardware-Resolved Misalignment:** Unaligned memory accesses complete natively in hardware across two memory beats without raising software traps.
- **RISC-V External Debug over JTAG:** JTAG Debug Transport Module (DTM) and Debug Module (0.13 spec) supporting halt, register and memory inspection, resume, and single-step.
- **FreeRTOS Preemptive Multi-Tasking:** FreeRTOS port with a five-stage simulation test suite (see below).
- **Clean Synthesizable RTL:** Pure SystemVerilog design with no proprietary IP, simulated with Verilator (full regression) and Icarus Verilog (smoke test).


---

## Resource Utilization

> These figures are from the revision before the synchronous-memory pipeline and have not been re-measured. The standalone-core rows are larger than the full SoC row, so at least one of them was built from a different revision or configuration.

Synthesized and implemented with **AMD Vivado 2023.2** targeting the **AMD Xilinx Artix-7 100T** (`xc7a100tcsg324-1`) on the Digilent Arty A7 evaluation board.

| Configuration | Slice LUTs | Registers (FF) | DSP48E1 | BRAM (36Kb) | Target Platform |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Core Only (Standalone OOC, M-mode)** | 7,418 | 2,092 | 12 | 0 | — |
| **Core Only (Secure M+U mode)** | 8,647 | 2,993 | 12 | 0 | — |
| **Full Evaluation SoC (Arty A7 Top)** | 6,646 | 2,147 | 12 | 8 | Digilent Arty A7 |

*Full Evaluation SoC includes the core, CLINT timer, UART controller, GPIOs, and 32 KB dedicated true dual-port Block RAM.*

---

## Benchmark Metrics

Measured on a Digilent Arty A7-100T at 20 MHz, **on the revision before the synchronous-memory pipeline**. The current revision has not been measured on the board yet.

| Benchmark | Per MHz | At 20 MHz |
| :--- | :--- | :--- |
| **CoreMark 1.0** (1100 iterations) | **2.913 CoreMark/MHz** | 58.3 CoreMark |
| **Dhrystone 2.1** (500,000 runs, no inlining) | **1.659 DMIPS/MHz** | 33.2 DMIPS |

Toolchain: GCC 14.2.0. CoreMark was built with `-march=rv32imc_zicsr`, Dhrystone with `-march=rv32im_zicsr`; all flags are in tests.md.


Code and data run from on-chip block RAM. To reproduce these figures use commit `b48ab6d`; [fpga/arty_bench/](fpga/arty_bench/) benchmarks the current revision.

Detailed results: **[tests.md](tests.md)**

---

## Requirements

| Tool | Version | Purpose |
| :--- | :--- | :--- |
| **Verilator** | 5.018 or later | Cycle-accurate RTL simulation for verification |
| **Icarus Verilog** | 12.0 or later | *(optional)* alternative simulator; the build scripts use Verilator |
| **Python** | 3.10 or later | Test-program builders, co-simulation, report generation |
| **RISC-V GCC** | 13.0 or later (`riscv-none-elf-*` or `riscv64-unknown-elf-*`) | Compiling RTOS firmware and FPGA test firmware |
| **Vivado** | 2023.2 *(optional)* | FPGA synthesis and implementation for Arty A7 |

Set `RISCV_TC=/path/to/toolchain/bin` to point at a non-`PATH` toolchain.

---

## Build & Test

A single top-level **Makefile** covers standard workflows. For fine-grained simulation control, every action is also accessible via `build.sh`.

### Makefile targets

```bash
make              # compile RTL + run self-checking smoke test
make rtos         # FreeRTOS preemptive demo + negative control
make rtos-suite   # full 5-stage RTOS verification battery
make clean        # remove simulation and build artifacts
make help         # list all targets
```

### All `build.sh` actions

```bash
./build.sh sim        # smoke test
./build.sh cosim      # co-simulate against the golden RV32IM ISA model
./build.sh rvfi       # RISC-V Formal Interface trace self-check
./build.sh zcb        # directed Zcb tests + negative control
./build.sh trig       # Sdtrig triggers raising a breakpoint exception
./build.sh trigger    # Sdtrig triggers entering Debug Mode, armed over JTAG
./build.sh directed   # one program per bug found by random co-simulation or review
./build.sh debug      # JTAG DTM + Debug Module, halt during a divide
./build.sh priv       # SECURE config: M/U privilege, PMP, Smepmp, triggers
./build.sh axi        # AXI4-Lite master bridge BFM test
./build.sh fpga       # FPGA SoC simulation (UART banner + LED blink)
./build.sh rtos       # FreeRTOS demo
./build.sh rtos-suite # full 5-stage RTOS verification suite
./build.sh clean      # remove build artifacts
./run_tests.sh        # full regression battery checked against tests/expected.txt
```

For in depth results and per-test details: **[tests.md](tests.md)**.

---

## FreeRTOS & RTOS Verification

FreeRTOS port tested in five stages in Verilator simulation (not yet run on the FPGA board):

| Stage | What is Verified | Result |
| :--- | :--- | :---: |
| **1 — Baseline Demo** | Preemptive tick, queue FIFO ordering, semaphores, preemption negative control | **PASS** |
| **2 — Smoke Suite** | Multi-tasking, preemption, register state preservation across switches, heap/stack safety | **PASS** |
| **3 — Interrupts** | CLINT timer, software interrupt, ISR notifications, 10 competing interrupts under load | **PASS** |
| **4 — Latency** | Interrupt and scheduler latency measured in simulation, 20 samples of one scenario (not a worst-case bound); values in [`rtos/README.md`](rtos/README.md) | **PASS** |
| **5 — Stress & RTA** | Three-task workload with mutex contention; 0 deadline misses on nominal run | **PASS** |

Detailed results and reproduction guide: [`rtos/README.md`](rtos/README.md).


---

## Repository Layout

```
3-SIPP-ESR/
├── Makefile                    top-level build entry point
├── build.sh                    fine-grained build & test driver
├── run_tests.sh                regression runner (checks against tests/expected.txt)
├── tests.md                    verification & test report
├── rtl/
│   ├── three_sipp_esr_core.sv   3-stage pipeline, predictor, forwarding
│   ├── three_sipp_esr_soc.sv    minimal SoC (IMEM, DRAM, CLINT, UART, tohost)
│   ├── three_sipp_esr_debug.sv  JTAG DTM + RISC-V Debug Module
│   ├── three_sipp_esr_axi_lite.sv  AXI4-Lite master bridge
│   ├── three_sipp_esr_uart.sv   UART peripheral
│   └── common/                 shared datapath leaf cells (ALU, MulDiv, RegFile,
│                               CSR, RVC, ImmGen, Branch, Decode, PMP)
├── tb/                         testbenches (smoke, RVFI, debug, priv, AXI, RTOS)
├── rtos/                       FreeRTOS port (kernel, BSP, verification apps)
├── fpga/                       FPGA SoC wrapper + Arty A7 XDC
├── programs/                   test-program builders
├── sw/                         assembly programs & bring-up firmware
├── tools/                      golden ISA model + co-simulation driver
├── docs/                       MkDocs documentation site
└── tests/                      regression golden output (expected.txt)
```

---

## License

Released under the [MIT License](LICENSE) — free for commercial, research, and academic use.
