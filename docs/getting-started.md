# Getting Started

## Prerequisites

- **Verilator 5.020 or later** — the simulator.
- **Python 3.10+** — the test-program builders and the golden co-simulation
  driver.
- a **RISC-V GCC** toolchain (`riscv-none-elf-gcc`) for the `fpga`, `rtos` and
  `rtos-suite` targets and for the benchmarks. The programs of the other
  tests are made by the Python builders, and images of the `sw/directed/` programs are
  stored in `tests/hex/`.
- *(optional)* **Vivado** for the FPGA flows.

## Build and run the smoke test

```bash
./build.sh
```

Expected output:

```
[TB] Loading IMEM from: programs/build/smoke.hex
[TB] Reset released
[TB] tohost write: 0x00000001 ...
[TB] PASS
```

## The other test targets

| Command | What it does |
|---------|--------------|
| `build.sh` (default) | compile the core + SoC, run the self-checking smoke test |
| `build.sh cosim` | run smoke, then compare its instruction trace with the golden RV32IM ISA model |
| `build.sh rvfi` | build the RVFI (RISC-V Formal Interface) self-check |
| `build.sh debug` | JTAG / Debug-Module self-check (halt, register and memory access, resume, single-step) |
| `build.sh priv` | `SECURE` config: M/U privilege, PMP, optional user-trap delegation, + trigger directed tests |
| `build.sh axi` | AXI4-Lite master bridge, exercised against a slave-memory BFM |
| `build.sh rtos` | build and run the FreeRTOS preemptive multitasking demo |
| `build.sh clean` | remove build artifacts |

The other targets are listed in the [Configuration Reference](configuration.md#build-driver-targets).

## Rebuilding the test programs

The `programs/*.py` builders emit the `.hex` images the testbenches load. They
run automatically as part of `build.sh`. The assembly programs under `sw/directed/` are
assembled again when a RISC-V GCC is on `PATH` or `RISCV_TC` points at its `bin/` directory.

## Next steps

- [Architecture](architecture.md) — the pipeline and datapath.
- [Instruction Set](isa.md) — supported extensions.
- [Verification](verification.md) — how the core is checked.
