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

A compact **RV32IMACB** core written in SystemVerilog. Built around a 3-stage in-order pipeline with zero load-use penalty, a 256-entry gshare branch predictor with 64-entry BTB, hardware misaligned memory support, Smepmp security, dual hardware watchpoint triggers (`Sdtrig`), and a verified FreeRTOS port, it targets hardened real-time embedded systems and high-throughput IoT edge platforms.

![diagram](diagram.svg)

---

## Overview

| | |
| :--- | :--- |
| **ISA** | `RV32IMACB_Zicsr_Zcb_Zbc_Zifencei` |
| **Pipeline** | 3-stage in-order (`Fetch` → `Execute` → `Memory-Writeback`) |
| **Branch Prediction** | 256-entry gshare + 64-entry BTB + Return Address Stack (RAS) |
| **Forwarding & Hazards**| Direct WB→EX forwarding with zero load-use stalls |
| **Security & Privilege**| Machine (M) and User (U) privilege modes, 8-region PMP with Smepmp |
| **Hardware Triggers** | Dual hardware breakpoint/watchpoint triggers (`Sdtrig`, `mcontrol6`) |
| **Bus Interfaces** | Native memory port + AXI4-Lite master bridge |
| **Debug** | RISC-V External Debug via JTAG (debug spec 0.13, DTM + DM) |
| **RTOS Support** | Validated FreeRTOS port with 63-cycle deterministic interrupt latency |
| **Target FPGA** | AMD Xilinx Artix-7 100T (Digilent Arty A7) |


---

## Features

- **Zero Load-Use Penalty:** Results are forwarded directly from writeback to execute, eliminating load-use stalls. Multiplies, divides, and hardware-resolved misaligned accesses are the only pipeline stalls.
- **Comprehensive Standard Extensions:** Complete support for `M` (hardware multiply/divide), `A` (atomic memory operations), `C` (compressed), `B` (Bitmanip `Zba`/`Zbb`/`Zbs`/`Zbc`), `Zcb`, and `Zifencei`.
- **Two-Tier Trust Model (`SECURE` Build):** Optional `SECURE` configuration adds Machine + User privilege rings, an 8-region PMP unit with Smepmp rules, and user-level trap delegation.
- **Hardware Breakpoint / Watchpoint Triggers:** Dual `Sdtrig` (`mcontrol6`) triggers: one for instruction address matching and one for load/store data address monitoring.
- **Hardware-Resolved Misalignment:** Unaligned memory accesses complete natively in hardware across two memory beats without raising software traps.
- **RISC-V External Debug over JTAG:** JTAG Debug Transport Module (DTM) and Debug Module (0.13 spec) supporting halt, register and memory inspection, resume, and single-step.
- **Hardened FreeRTOS Preemptive Multi-Tasking:** Verified FreeRTOS kernel with deterministic 63-cycle interrupt latency and 316-cycle task switch time.
- **Clean Synthesizable RTL:** Pure SystemVerilog design with no proprietary IP, tested and verified across Icarus Verilog, Verilator, and Vivado.


---

## Resource Utilization

Synthesized and implemented with **AMD Vivado 2023.2** targeting the **AMD Xilinx Artix-7 100T** (`xc7a100tcsg324-1`) on the Digilent Arty A7 evaluation board.

| Configuration | Slice LUTs | Registers (FF) | DSP48E1 | BRAM (36Kb) | Target Platform |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Core Only (Standalone OOC, M-mode)** | 7,418 | 2,092 | 12 | 0 | — |
| **Core Only (Secure M+U mode)** | 8,647 | 2,993 | 12 | 0 | — |
| **Full Evaluation SoC (Arty A7 Top)** | 6,646 | 2,147 | 12 | 8 | Digilent Arty A7 |

*Full Evaluation SoC includes the core, CLINT timer, UART controller, GPIOs, and 32 KB dedicated true dual-port Block RAM.*

---

## Benchmark Metrics

Measured on a Digilent Arty A7-100T at 20 MHz.

| Benchmark | Per MHz | At 20 MHz |
| :--- | :--- | :--- |
| **CoreMark 1.0** (1100 iterations) | **2.913 CoreMark/MHz** | 58.3 CoreMark |
| **Dhrystone 2.1** (500,000 runs, no inlining) | **1.659 DMIPS/MHz** | 33.2 DMIPS |

Toolchain: GCC 14.2.0.

- CoreMark: `-march=rv32imc_zicsr -mabi=ilp32 -O3 -funroll-all-loops -finline-limit=10000 --param max-inline-insns-auto=200 -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2`
- Dhrystone: `-march=rv32im_zicsr -mabi=ilp32 -O3 -fno-inline -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2`


Code and data run from on-chip block RAM. To reproduce, see [fpga/arty_bench/](fpga/arty_bench/).

Detailed results: **[tests.md](tests.md)**

---

## Requirements

| Tool | Version | Purpose |
| :--- | :--- | :--- |
| **Verilator** | 5.018 or later | Cycle-accurate RTL simulation for verification |
| **Icarus Verilog** | 12.0 or later | Core simulation (`iverilog` / `vvp`) |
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
./build.sh trig       # Sdtrig hardware trigger tests
./build.sh debug      # JTAG DTM + Debug Module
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

FreeRTOS port verified across 5 engineering stages in cycle-accurate Verilator simulation:

| Stage | What is Verified | Result |
| :--- | :--- | :---: |
| **1 — Baseline Demo** | Preemptive tick, queue FIFO ordering, semaphores, preemption negative control | **PASS** |
| **2 — Smoke Suite** | Multi-tasking, preemption, register state preservation across switches, heap/stack safety | **PASS** |
| **3 — Interrupts** | CLINT timer, software interrupt, ISR notifications, 10 competing interrupts under load | **PASS** |
| **4 — Latency** | Interrupt latency (63 cycles, zero jitter) and scheduler latency (316 cycles) | **PASS** |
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
