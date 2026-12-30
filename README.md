<div align="center">

# 3-SIPP-ESR

<p align="center">
  <img src="https://img.shields.io/badge/ISA-RV32IMACB-2ea44f" alt="ISA"/>
  <img src="https://img.shields.io/badge/CoreMark%2FMHz-3.76-0969da" alt="CoreMark/MHz"/>
  <img src="https://img.shields.io/badge/DMIPS%2FMHz-1.72-0969da" alt="DMIPS/MHz"/>
  <img src="https://img.shields.io/badge/Artix--7-105%20MHz-0969da" alt="Artix-7 clock"/>
  <img src="https://img.shields.io/badge/riscv--arch--test-273%2F273-2ea44f" alt="riscv-arch-test"/>
  <img src="https://img.shields.io/badge/License-MIT-lightgrey" alt="License"/>
</p>

<p align="center">
  <a href="#performance">Performance</a> ·
  <a href="#verification">Verification</a> ·
  <a href="#build--test">Build &amp; Test</a> ·
  <a href="tests.md">Test report</a> ·
  <a href="https://or5.org">or5.org</a> ·
  <a href="https://www.linkedin.com/company/open-risc-v/">LinkedIn</a>
</p>

</div>

**A full-featured 3-stage microcontroller core.** 3-SIPP-ESR combines RV32IMACB, optional user mode with physical memory protection, JTAG debug, hardware triggers and a FreeRTOS port, and scales down to a compact configuration under 3,000 LUTs.

![diagram](diagram.svg)

---

## Overview

| | |
| :--- | :--- |
| **ISA** | `RV32IMACB_Zicsr_Zicntr_Zifencei_Zbc_Zicond_Zcb` |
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

- **Ordinary memories:** the address is presented one clock before the data, so rising-edge block RAM or SRAM macros work without half-cycle paths
- **Short multi-cycle operations:** divides take 3 to 20 cycles, misaligned accesses one extra beat, atomic read-modify-writes two
- **Triggers:** each one is an instruction-address breakpoint or a load/store address watchpoint (equal match), and can raise a breakpoint exception or enter Debug Mode
- **Debugger functions:** halt, resume, single-step, register and memory inspection
- **User-level trap delegation** (the withdrawn `N` draft) is a separate option, off by default
- **Plain SystemVerilog** without proprietary IP

---

## Performance

Measured on a Digilent Arty A7-100T, code and data in on-chip block RAM, GCC 14.2.0. CoreMark uses the unmodified EEMBC sources and runs for more than 10 seconds; Dhrystone is built without inlining.

| Benchmark | Default | at 105 MHz | Compact | at 110 MHz |
| :--- | :---: | :---: | :---: | :---: |
| CoreMark, `rv32im` | **3.755 CoreMark/MHz** | 394.3 CoreMark | **3.755 CoreMark/MHz** | 413.1 CoreMark |
| CoreMark, `rv32imc` | **3.605 CoreMark/MHz** | 378.5 CoreMark | **3.605 CoreMark/MHz** | 396.5 CoreMark |
| Dhrystone 2.1 | **1.725 DMIPS/MHz** | 181.1 DMIPS | **1.725 DMIPS/MHz** | 189.7 DMIPS |

Board logs and the steps to reproduce the scores: [fpga/arty_bench/](fpga/arty_bench/).

---

## FPGA Implementation

Core only, placed and routed with AMD Vivado 2023.2 for the Artix-7 `xc7a100tcsg324-1` (slowest speed grade).

| | Default | Compact |
| :--- | :---: | :---: |
| Clock (timing met) | 105 MHz | 110 MHz |
| LUTs | 5,225 | **2,969** |
| Registers | 1,741 | 1,144 |
| DSP blocks | 4 | 4 |
| Block RAM | 0 | 0 |
| ISA | RV32IMACB, M-mode | RV32IMAC, M and U mode |
| JTAG debug, triggers, event counters | yes | no |

All parameters, including the compact and `SECURE` configurations: [docs/configuration.md](docs/configuration.md).

---

## Verification

| Method | Result |
| :--- | :--- |
| RISC-V architecture tests (`riscv-arch-test`, Sail reference) | **192 / 192**; `SECURE=1` **273 / 273**; compact **165 / 165** |
| Random programs compared with Spike, User mode and PMP included | 2 million instructions per configuration, no difference beyond those the specification allows |
| Random Machine-mode programs in lockstep with a reference model | 2 million instructions per configuration, 0 mismatches |
| All 32-bit and 16-bit instruction codes against a reference | no difference in any configuration |
| Bounded formal verification (`riscv-formal`) | **110 / 110** checks; `SECURE=1` **110 / 110**; compact **78 / 78** |
| Divide handshake, proof by induction | proven for all configurations |
| PMP access faults (`SECURE=1`), proof by induction | proven for 8 entries, Smepmp not included |
| Upstream `riscv-tests` | 112 / 113; `SECURE=1` 113 / 113 |
| Regression and FreeRTOS suite | all pass |
| Hardware | CoreMark and Dhrystone validated on the Arty A7-100T, default and compact configurations |

Versions, compiler flags, configurations and logs behind each result: [tests.md](tests.md).

---

## Requirements

| Tool | Version | Purpose |
| :--- | :--- | :--- |
| **Verilator** | 5.018 or later | Cycle-accurate RTL simulation for verification |
| **Icarus Verilog** | 12.0 or later | *(optional)* alternative simulator; the build scripts use Verilator |
| **Python** | 3.10 or later | Test-program builders, co-simulation, report generation |
| **RISC-V GCC** | 13.0 or later (`riscv-none-elf-*` or `riscv64-unknown-elf-*`) | Compiling RTOS firmware and FPGA test firmware |
| **Vivado** | 2023.2 *(optional)* | FPGA builds |

Set `RISCV_TC=/path/to/toolchain/bin` to point at a non-`PATH` toolchain.

---

## Build & Test

```bash
./build.sh sim        # smoke test
./build.sh cosim      # co-simulate against the golden RV32IM ISA model
./build.sh rvfi       # RISC-V Formal Interface trace self-check
./build.sh zcb        # directed Zcb tests + negative control
./build.sh trig       # Sdtrig triggers raising a breakpoint exception
./build.sh trigger    # Sdtrig triggers entering Debug Mode, armed over JTAG
./build.sh compact    # smoke and directed programs on the compact configuration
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

`make` runs the smoke test; `make help` lists the shortcuts for the other scripts.

---

## FreeRTOS & RTOS Verification

FreeRTOS port, tested in five stages in Verilator simulation:

| Stage | What is Verified | Result |
| :--- | :--- | :---: |
| **1 — Baseline Demo** | Preemptive tick, queue FIFO ordering, semaphores, preemption negative control | **PASS** |
| **2 — Smoke Suite** | Multi-tasking, preemption, register state preservation across switches, heap/stack safety | **PASS** |
| **3 — Interrupts** | CLINT timer, software interrupt, ISR notifications, 10 competing interrupts under load | **PASS** |
| **4 — Latency** | Interrupt and scheduler latency measured in simulation, 20 samples of one scenario (not a worst-case bound) | **PASS** |
| **5 — Stress & RTA** | Three-task workload with mutex contention; 0 deadline misses on nominal run | **PASS** |

Measured values and reproduction guide: [`rtos/README.md`](rtos/README.md).

---

## Repository Layout

```
3-SIPP-ESR/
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
