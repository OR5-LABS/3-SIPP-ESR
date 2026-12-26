# Configuration Reference

3-SIPP-ESR is configured at build time. The most important switch is the `SECURE`
configuration; individual features can be included or omitted to trade area for
capability.

## Configurations

| Configuration | Privilege | PMP / Smepmp | Debug triggers | Use case |
|---------------|-----------|------------|----------------|----------|
| **Default** | Machine only | — | breakpoint / watchpoint | smallest footprint |
| **`SECURE`** | Machine + User (+ user-trap delegation) | 8-region PMP + Smepmp | breakpoint / watchpoint | isolation & introspection |

Enable the secure configuration with the `SECURE` parameter of `three_sipp_es_core`
/ `three_sipp_es_soc`, or at compile time with `-DTHREE_SIPP_ES_SECURE` (read by
`three_sipp_es_soc`).

## Always present

- 3-stage in-order pipeline, synchronous-read memory ports
- RV32IMAC + `B` (Zba/Zbb/Zbs) + `Zbc` + `Zcb`
- two `mcontrol6` debug triggers
- gshare + BTB + RAS branch predictor
- hardware misaligned load/store
- machine-mode traps, timers, and interrupts
- RISC-V External Debug (JTAG DTM + Debug Module)
- native memory interface

## Optional / configurable

| Feature | How | Notes |
|---------|-----|-------|
| User mode + user-trap delegation | `SECURE` | M/U privilege; delegation follows the withdrawn `N` draft (never ratified) |
| PMP + Smepmp | `SECURE` | 8 regions, TOR/NA4/NAPOT, `mseccfg` |
| Debug triggers | always (both builds) | two `mcontrol6` triggers, execute + load/store match |
| Load/multiply forwarding | `LOAD_STALL` | 1 (default): one stall cycle before an immediate use; 0: same-cycle forwarding, longer clock path |
| Predictor | `BPRED`, `BHT_BITS`, `BTB_BITS`, `GHR_BITS` | on; 256 counters, 128 BTB entries, 4 history bits |
| AXI4-Lite bridge | `three_sipp_es_axi_lite` | standalone block, not connected to the core (see [Bus Integration](bus-integration.md)) |
| FreeRTOS | `rtos/` | preemptive RTOS port + demo |

## Build-driver targets

| Target | Meaning |
|--------|---------|
| `sim` | compile + smoke (default) |
| `cosim` | + golden-model co-simulation |
| `rvfi` | RVFI self-check |
| `zcb` | directed Zcb test + negative control |
| `trig` | trigger tests (breakpoint exception) on the default SoC |
| `trigger` | triggers that enter Debug Mode, armed over JTAG |
| `directed` | one program per bug found by random co-simulation or review |
| `debug` | JTAG / Debug-Module self-check, halt during a divide |
| `priv` | `SECURE`: M/U privilege, user-trap delegation, PMP, Smepmp + trigger tests |
| `axi` | AXI4-Lite master BFM test |
| `fpga` | FPGA SoC simulation (UART banner + LED) |
| `rtos` | FreeRTOS preemptive multitasking demo |
| `clean` | remove build artifacts |

See [Getting Started](getting-started.md) to run them.
