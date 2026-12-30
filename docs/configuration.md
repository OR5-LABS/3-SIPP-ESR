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
| `compact` | smoke and directed programs on the compact configuration |
| `directed` | one program per bug found by random co-simulation or review |
| `debug` | JTAG / Debug-Module self-check, halt during a divide |
| `priv` | `SECURE`: M/U privilege, user-trap delegation, PMP, Smepmp + trigger tests |
| `axi` | AXI4-Lite master BFM test |
| `fpga` | FPGA SoC simulation (UART banner + LED) |
| `rtos` | FreeRTOS preemptive multitasking demo |
| `clean` | remove build artifacts |

See [Getting Started](getting-started.md) to run them.

## Compact configuration

RV32IMAC with Machine and User mode, **without memory protection**, bit manipulation,
external debug, triggers or event counters. The parameters are in one place,
`rtl/three_sipp_esr_compact.svh`; compile the SoC with `-DTHREE_SIPP_ES_COMPACT` to use them.
The default configuration is not affected by any of this.

On the board (Arty A7-100T, full build of `579c33a`): **110 MHz, 2,969 LUTs**, 3.755 CoreMark/MHz `rv32im`, 3.605 `rv32imc`, 1.725 DMIPS/MHz. Logs: [fpga/arty_bench/results/compact/](../fpga/arty_bench/results/compact/).
The build of the previous RTL (`18a3d91`) had 2,935 LUTs; the build script changed at the same time (0.4 ns extra margin, second routing pass).

Earlier estimates (RTL `7d4cf72`):

| | Compact | Source |
| :--- | :--- | :--- |
| LUTs / registers, core | **2,948** / 1,151 | quick place and route at 110 MHz |
| LUTs / registers, whole benchmark design | 3,018 / 1,286 | same run |
| Clock | 109.4 MHz (WNS -0.052 ns at 110 MHz) | same run |
| CoreMark/MHz | 3.604 (`rv32imc`), 3.755 (`rv32im`) | simulation, 10 iterations |
| DMIPS/MHz | 1.724 (`rv32im`) | simulation, 20,000 runs |

Per MHz it is as fast as the default configuration: it keeps the 128-entry BTB and the fast
divider. The area comes from the features left out and from `SMALL=1`, which builds the same
behaviour with fewer LUTs (no BTB valid bits, no separate PC adders, shared comparators).

| Parameter | Default | Compact | Meaning |
| :--- | :---: | :---: | :--- |
| `SMALL` | 0 | 1 | same cycles, fewer LUTs |
| `BTB_TGTW` | 31 | 19 | stored target bits; a jump out of the current 1 MB region is always mispredicted (correct, but slower) |
| `BTB_TAGW` | 11 | 11 | partial tag bits; fewer bits cause more false hits |

What each choice costs (area: synthesis only, core alone; speed: simulation):

| Variant of the compact core | LUTs | CoreMark/MHz `rv32imc` | DMIPS/MHz `rv32im` |
| :--- | :---: | :---: | :---: |
| **Compact** | 2,952 | 3.604 | 1.724 |
| `FAST_DIV=0` | 2,732 | 3.604 | 1.704 |
| `SMALL=0`, full targets | 3,239 | 3.604 | 1.724 |
| `BTB_BITS=6` (64 entries) | 2,900 | 3.596 | 1.626 |
| `BTB_BITS=5` (32 entries) | 2,882 | 3.590 | 1.505 |
| `NPMP=4` | 3,944 | 2.775 | 1.724 |
| `HPM=1` | 3,502 | 3.604 | 1.724 |

The benchmarks are small programs; larger code gains more from the predictor and may also
suffer more from the shortened targets. Compressed code with PMP is slower because every
32-bit instruction that spans two words needs a second PMP lookup: this applies to the
full-size `SECURE=1` build too (2.775 CoreMark/MHz with `rv32imc`, 3.755 with `rv32im`).

## Area by option

Core alone, synthesis only (Vivado 2023.2, Artix-7), RTL commit `5c6d78f`. These are not
placed-and-routed figures, and no clock was measured for them. Each uses 4 DSP blocks.

| Configuration | LUTs | Registers |
| :--- | :---: | :---: |
| First compact version (32-entry BTB, slow divider) | 2,767 | 1,185 |
| The same, no branch predictor (`BPRED=0`) | 2,463 | 1,015 |
| The same with 4 PMP entries (`NPMP=4`) | 3,838 | 1,407 |
| Default (`SECURE=0`) | 5,309 | 1,897 |
| `SECURE=1` | 6,482 | 2,274 |

Effect of removing one option from `SECURE=1`:

| Option | LUTs | Registers |
| :--- | :---: | :---: |
| `NPMP=0` | -1,052 | -370 |
| `ZB=0` | -526 | -42 |
| `FAST_DIV=0` | -234 | -63 |
| `BTB_BITS=5 BHT_BITS=6` | -199 | -96 |
| `TRIGGERS=0` | -158 | -119 |
| `DEBUG=0` | -91 | -102 |
| `HPM=0` | **+275** | -285 |

`HPM=0` alone came out larger in LUTs although it removes 285 registers; the cause has not been
investigated. Raw output: [area_sweep.txt](https://github.com/OR5-LABS/3-SIPP-ESR/blob/main/tests/results/area_sweep.txt).
