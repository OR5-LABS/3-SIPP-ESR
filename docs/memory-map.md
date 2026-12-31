# Memory Map

The reference SoC (`rtl/three_sipp_esr_soc.sv`) wires the core to instruction and data
memory plus a small set of memory-mapped peripherals.

| Region | Role |
|--------|------|
| **IMEM** | 32 KB instruction memory at `0x0000_0000` (loaded from a `.hex` image via `+IMEM=`) |
| **DRAM** | 32 KB data memory at `0x8000_0000` |
| **CLINT** | core-local interruptor — `mtime` / `mtimecmp` (timer) + software-interrupt register, at `0x0200_0000` |
| **UART** | console peripheral at `0x1000_0000` |
| **tohost** | test-completion handshake at `0x2000_0000` — a store of `1` signals PASS to the testbench |

## CLINT (timer)

The CLINT exposes a free-running `mtime` and a `mtimecmp` compare register.
When `mtime >= mtimecmp` the machine-timer interrupt (`mip.MTIP`) is raised.
This is the tick source used by the [FreeRTOS port](verification.md) and by the
timer-interrupt tests.

## UART

In this SoC the UART is the transmit console: writing a byte to its data register
emits a character (surfaced on the simulation console). It is the standard-
output path for the RTOS demo and bring-up firmware.

## Integrating your own map

The core presents synchronous-read instruction and load/store ports with
one-cycle response (see [Bus Integration](bus-integration.md)); the SoC is just one way to
wire them up. The DRAM, UART and
`tohost` addresses are parameters of `three_sipp_es_soc`; the IMEM and CLINT addresses are
set in its code.
