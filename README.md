<div align="center">

# 3-SIPP-ESR

**3-stage in-order RV32IMACB microcontroller core with optional User mode and memory protection, JTAG debug, hardware triggers and a FreeRTOS port**

<p align="center">
  <img src="https://img.shields.io/badge/ISA-RV32IMACB-orange" alt="ISA"/>
  <img src="https://img.shields.io/badge/Pipeline-3--stage%20in--order-purple" alt="Pipeline"/>
  <img src="https://img.shields.io/badge/CoreMark%2FMHz-3.76-0969da" alt="CoreMark/MHz"/>
  <img src="https://img.shields.io/badge/DMIPS%2FMHz-1.72-0969da" alt="DMIPS/MHz"/>
  <img src="https://img.shields.io/badge/Artix--7-105%20MHz-0969da" alt="Artix-7 clock"/>
  <a href="https://github.com/OR5-LABS/3-SIPP-ESR/actions/workflows/ci.yml"><img src="https://github.com/OR5-LABS/3-SIPP-ESR/actions/workflows/ci.yml/badge.svg" alt="CI"/></a>
  <img src="https://img.shields.io/badge/License-MIT-green" alt="License"/>
  <a href="https://www.linkedin.com/company/open-risc-v/"><img src="https://img.shields.io/badge/LinkedIn-Follow-0077B5" alt="LinkedIn"/></a>
  <a href="https://or5.org"><img src="https://img.shields.io/badge/Visit-or5.org-brightgreen" alt="or5.org"/></a>
</p>

</div>

![Block diagram of 3-SIPP-ESR: three pipeline stages, bit manipulation, triggers, memory protection and debug module](diagram.svg)

## Overview

3-SIPP-ESR is a synthesizable SystemVerilog core for microcontrollers and FPGA soft cores. It executes from ordinary synchronous memories and predicts branches in the fetch stage. Three configurations are described: the default Machine-mode core, the `SECURE` build with User mode and PMP, and a compact RV32IMAC core of 2,969 LUTs.

| | |
| :--- | :--- |
| **ISA** | `RV32IMACB_Zicsr_Zifencei_Zbc_Zicond_Zcb` |
| **Pipeline** | 3 stages, in-order, single issue: fetch, execute, memory/writeback |
| **Branch prediction** | 256-entry gshare, 128-entry BTB, 8-entry return address stack |
| **Memory protection** | 8-region PMP with Smepmp (`SECURE`) |
| **Triggers** | Two `mcontrol6` triggers: PC breakpoint or load/store watchpoint |
| **Privilege modes** | Machine; Machine and User with `SECURE` |
| **Interrupts** | Machine timer, software and external, direct vector |
| **Memory interface** | Separate instruction and data ports, data one clock after the address |
| **Debug** | RISC-V External Debug 0.13 over JTAG |
| **Target FPGA** | AMD Artix-7 100T (Digilent Arty A7) |

## Features

- **Forwarding:** dependent ALU instructions run back to back; loads and multiplies cost one cycle when the next instruction uses the result
- **Fast divider:** 3 to 20 cycles, two quotient bits per cycle
- **Misaligned accesses:** loads and stores handled in hardware, one extra cycle across a word boundary
- **Event counters:** `mcycle`, `minstret` and four programmable counters
- **Debugger functions:** halt, resume, single-step, register and memory access
- **FreeRTOS port:** board support package and a five-stage test suite in simulation
- **Configurable:** bit manipulation, debug, triggers, counters, PMP entries, divider and predictor are parameters

## Performance

Measured on the Arty A7-100T with code and data in on-chip block RAM, GCC 14.2.0. Benchmark design and commands: [fpga/arty_bench](fpga/arty_bench/).

| Benchmark | Per MHz | Default, 105 MHz | Compact, 110 MHz |
| :--- | :---: | :---: | :---: |
| CoreMark, `rv32im` | **3.755** | 394.3 | 413.1 |
| CoreMark, `rv32imc` | **3.605** | 378.5 | 396.5 |
| Dhrystone 2.1 (DMIPS) | **1.725** | 181.1 | 189.7 |

## FPGA Implementation

The core in the benchmark SoC, placed and routed with AMD Vivado 2023.2 for the Artix-7 `xc7a100tcsg324-1`.

| | Default | Compact |
| :--- | :---: | :---: |
| Clock | 105 MHz | 110 MHz |
| LUTs | 5,225 | 2,969 |
| Registers | 1,741 | 1,144 |
| DSP blocks | 4 | 4 |
| Block RAM | 0 | 0 |

## Verification

| Method | Result |
| :--- | :--- |
| RISC-V architecture tests | 192 / 192 default, 273 / 273 `SECURE`, 165 / 165 compact |
| Random programs against Spike | 2 million instructions per configuration, every result equal or allowed by the specification |
| Formal checks (`riscv-formal`, bounded) | 110 / 110 default, 110 / 110 `SECURE`, 78 / 78 compact |
| Induction proofs | PMP access faults with `mseccfg` = 0, divide handshake, reserved codes, interrupt progress |
| Regression, FreeRTOS and board benchmarks | all pass |

Full report: [tests.md](tests.md)

## Getting Started

### Requirements

| Tool | Version | Purpose |
| :--- | :--- | :--- |
| Verilator | 5.020 or later | RTL simulation |
| Python | 3.10 or later | Test-program builders and co-simulation |
| RISC-V GCC | 13.2 or later | FreeRTOS, FPGA and benchmark firmware |
| Vivado | 2023.2 | FPGA builds |

Set `RISCV_TC` to the `bin` directory of the toolchain if it is not on `PATH`.

### Build and test

```bash
./build.sh sim          # smoke test
./build.sh directed     # directed programs
./build.sh priv         # User mode, PMP, Smepmp and triggers
./build.sh debug        # JTAG debug module
./build.sh rtos-suite   # FreeRTOS test suite
./run_tests.sh          # regression, compared with tests/expected.txt
```

All targets: [docs/configuration.md](docs/configuration.md#build-driver-targets).

## Configuration

| Parameter | Default | Compact | Selects |
| :--- | :---: | :---: | :--- |
| `SECURE` | 0 | 1 | User mode, and PMP if `NPMP` > 0 |
| `NPMP` | 8 | 0 | PMP entries, used with `SECURE` |
| `ZB` | 1 | 0 | Bit manipulation and `Zicond` |
| `DEBUG` | 1 | 0 | External debug |
| `TRIGGERS` | 1 | 0 | Hardware triggers |
| `HPM` | 1 | 0 | Programmable event counters |

All parameters, with area and speed of each option: [docs/configuration.md](docs/configuration.md).

## Repository Layout

```
3-SIPP-ESR/
├── rtl/         core, SoC, debug module, UART, AXI4-Lite bridge
│   └── common/  datapath units: ALU, divider, CSR, PMP, decoder
├── tb/          testbenches
├── sw/          directed programs and bring-up firmware
├── programs/    test-program builders
├── tests/       expected results, formal and Spike benches
├── tools/       golden model and co-simulation
├── rtos/        FreeRTOS port and tests
├── fpga/        Arty A7 designs, benchmarks
└── docs/        documentation
```

## Documentation

- [Test report](tests.md)
- [Architecture](docs/architecture.md), [instruction set](docs/isa.md), [CSRs](docs/csrs.md), [traps and interrupts](docs/traps-and-interrupts.md)
- [Configuration](docs/configuration.md), [memory map](docs/memory-map.md), [bus integration](docs/bus-integration.md)
- [Privilege and PMP](docs/privilege-and-security.md), [debug and triggers](docs/debug.md), [branch prediction](docs/branch-prediction.md)
- [FreeRTOS](rtos/README.md), [FPGA bring-up](docs/fpga.md), [board benchmarks](fpga/arty_bench/README.md)

## License

Released under the [MIT License](LICENSE).
