# Configuration Reference

3-SIPP-ESR is configured at build time. The most important switch is the `SECURE`
configuration; individual features can be included or omitted to trade area for
capability.

## Configurations

| Configuration | Privilege | PMP / Smepmp | Debug triggers | Use case |
|---------------|-----------|------------|----------------|----------|
| **Default** | Machine only | — | breakpoint / watchpoint | smallest footprint |
| **`SECURE`** | Machine + User | 8-region PMP + Smepmp | breakpoint / watchpoint | isolation & introspection |

Enable the secure configuration with the `SECURE` parameter of `three_sipp_es_core`
/ `three_sipp_es_soc`, or at compile time with `-DTHREE_SIPP_ES_SECURE` (read by
`three_sipp_es_soc`).

## Always present

- 3-stage in-order pipeline, synchronous-read memory ports
- RV32IMAC
- hardware misaligned load/store
- machine-mode traps, timers, and interrupts
- native memory interface

## Optional / configurable

| Feature | How | Notes |
|---------|-----|-------|
| User mode | `SECURE` | off; M/U privilege, `mstatus.TW` and `MPRV` |
| PMP + Smepmp | `SECURE`, `NPMP` | 8 regions with `SECURE` (`NPMP` = 0 to 8; 0 removes PMP and `mseccfg`), TOR/NA4/NAPOT |
| User-level traps | `USER_TRAPS` (needs `SECURE`) | **off**; `medeleg`, `uret` and the `u*` CSRs of the withdrawn `N` draft (never ratified). A standard M+U core has no `medeleg` |
| Bit manipulation | `ZB` | on; `Zba`, `Zbb`, `Zbc`, `Zbs`, `Zicond`. With 0 these are illegal, and so are the `Zcb` instructions that expand to them (`c.sext.b`, `c.sext.h`, `c.zext.h`) |
| External debug | `DEBUG` | on; halt, single-step, abstract register access in the core |
| Debug triggers | `TRIGGERS` | on; two `mcontrol6` triggers, execute + load/store match |
| Event counters | `HPM` | on; with 0 `mhpmcounter3..6` and their selectors read 0 |
| Divider | `FAST_DIV` | 1 (default): two quotient bits per cycle, aligned start; 0: one bit per cycle, smaller |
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

## Compact configuration

`SECURE=1 ZB=0 DEBUG=0 TRIGGERS=0 HPM=0 NPMP=0 FAST_DIV=0 BTB_BITS=5 BHT_BITS=6` leaves
RV32IMAC with Machine and User mode, without memory protection. It is covered by random
co-simulation. Its area and clock have not been measured yet.

See [Getting Started](getting-started.md) to run them.
