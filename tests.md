# Test Report: 3-SIPP-ESR

## Contents

1. [Summary](#1-summary)
2. [Repository regression](#2-repository-regression)
3. [Directed tests](#3-directed-tests)
4. [RISC-V architecture tests](#4-risc-v-architecture-tests)
5. [Random programs](#5-random-programs)
6. [Upstream riscv-tests](#6-upstream-riscv-tests)
7. [Formal checks](#7-formal-checks)
8. [FreeRTOS](#8-freertos)
9. [Check of all instruction codes](#9-check-of-all-instruction-codes)
10. [Test bench quality](#10-test-bench-quality)
11. [Board measurements](#11-board-measurements)
12. [FPGA implementation](#12-fpga-implementation)
13. [Tool versions](#13-tool-versions)
14. [Errors found and fixed](#14-errors-found-and-fixed)
15. [Reproducing the results](#15-reproducing-the-results)

## 1. Summary

Tested RTL: commit `579c33a`; later commits change only comments in `rtl/`. Results of another commit name it.

| Configuration | Parameters | Content |
| :--- | :--- | :--- |
| Default | `SECURE=0` | RV32IMACB, Machine mode, debug, triggers |
| `SECURE=1` | `SECURE=1` | the same with User mode and 8 PMP entries with Smepmp |
| Compact | [three_sipp_esr_compact.svh](rtl/three_sipp_esr_compact.svh) | RV32IMAC, Machine and User mode |

| Test | What it checks | Amount | Result | Section |
| :--- | :--- | :--- | :--- | :---: |
| Repository regression | every unit and interface, in simulation | 12 entries | all pass | [2](#2-repository-regression) |
| Directed programs | one case per program | 31 + 24 programs | all pass | [3](#3-directed-tests) |
| Architecture tests | instructions, traps, interrupts, PMP | 192, 273 and 165 programs | all pass | [4](#4-risc-v-architecture-tests) |
| Random programs against Spike | full architectural state per instruction | 6,210,221 instructions | equal, or allowed by the specification | [5](#5-random-programs) |
| Random programs against the project's own model | registers, stores, traps, interrupts | 8,000,000 instructions | 0 mismatches | [5](#5-random-programs) |
| Upstream `riscv-tests` | instructions and Machine mode | 113 programs, 3 configurations | 112, 113 and 76 pass | [6](#6-upstream-riscv-tests) |
| `riscv-formal` | instruction semantics and pipeline consistency, bounded | 298 checks | all pass | [7](#7-formal-checks) |
| Proofs by induction | divide handshake, PMP, interrupts, reserved codes | 4 properties | proven | [7](#7-formal-checks) |
| FreeRTOS | scheduler, interrupts, latency, load | 5 stages, 2 configurations | all pass | [8](#8-freertos) |
| All instruction codes | which codes trap | 2<sup>30</sup> 32-bit and all 16-bit codes | no difference | [9](#9-check-of-all-instruction-codes) |
| Planted bugs | whether the tests find errors | 18 + 19 + 3 | all found | [10](#10-test-bench-quality) |
| Board | CoreMark and Dhrystone at 105 and 110 MHz | 6 runs | all validated | [11](#11-board-measurements) |

## 2. Repository regression

`./run_tests.sh` runs the entries and compares exit code and number of PASS lines with [tests/expected.txt](tests/expected.txt).

| Entry | What it checks | Configuration | PASS lines | Result |
| :--- | :--- | :--- | :---: | :---: |
| `build.sh sim` | smoke program: ALU, multiply, divide, branches, loads, stores, CSRs, trap and return | default | 1 | pass |
| `build.sh cosim` | 142 instructions of the smoke program against a Python RV32IM model | default | 1 | pass |
| `build.sh rvfi` | order, PC continuity, `x0` and instruction word on the RVFI trace, 143 instructions | default | 2 | pass |
| `build.sh zcb` | the `Zcb` instructions, and a control with a wrong expected value | default | 3 | pass |
| `build.sh trig` | triggers that raise a breakpoint exception: execute and store, hit and miss | default | 6 | pass |
| `build.sh directed` | 31 directed programs ([section 3](#3-directed-tests)) | default, `SECURE=1` | 32 | pass |
| `build.sh compact` | smoke program and 22 directed programs | compact | 24 | pass |
| `build.sh debug` | JTAG debug: halt, registers, CSRs, memory, resume, single-step; 60 halts in a divide loop; halts and steps against interrupts | default | 3 | pass |
| `build.sh trigger` | triggers that enter Debug Mode, armed over JTAG: PC and store address, hit and miss | default | 1 | pass |
| `build.sh priv` | 24 privilege, PMP and trigger programs ([section 3](#3-directed-tests)) | `SECURE=1`, `USER_TRAPS=1` | 25 | pass |
| `build.sh axi` | AXI4-Lite bridge against a slave model with wait states and error responses | bridge | 1 | pass |
| `build.sh fpga` | FPGA SoC: UART banner and LEDs | default | 1 | pass |

## 3. Directed tests

Programs in `sw/directed/` (31 programs; `soc_*` run on the default SoC, `socs_*` on the `SECURE` SoC, the others on the `SECURE` core):

| Program | Checks |
| :--- | :--- |
| `undef_system` | `ECALL`, `EBREAK`, `MRET` and `WFI` with a register field that is not zero, SYSTEM with `funct3` = 100 and MISC-MEM with `funct3` above 1 are illegal instructions, in Machine and in User mode; the defined ones still work |
| `soc_undef_system` | the same on the default configuration, Machine mode |
| `soc_irq_window` | an interrupt that a CSR write or `MRET` enables is taken before the next instruction |
| `socs_irq_mret` | the same for `MRET` to User mode; no user instruction runs first |
| `pmp_stale` | an access or instruction over two words, directly after a write to the PMP registers, `mseccfg` or `mstatus`, is checked with the new state |
| `pmp_illegal_mtval` | `mtval` of an illegal instruction in load or store format is not the data address |
| `mtval_compressed` | `mtval` of an illegal compressed instruction is not its expanded form (failed in the compact configuration) |
| `div_twice` | with PMP, a divide right after another one returns its own result (bug found by a formal check, fixed in `6326e65`) |
| `md_after_misaligned` | a multiply or divide directly after a misaligned load uses the whole loaded value |
| `wfi` | `WFI` is legal in M-mode |
| `mepc_bit0` | `mepc[0]` always reads 0 |
| `minstret_trap` | a trapping instruction is not counted as retired |
| `btb_stale` | a prediction trained on a jump does not divert the instruction that replaced it (store + `FENCE.I`) |
| `soc_idle_irq` | a timer interrupt is taken in a loop that holds only a jump or a branch, and `mepc` is that loop |
| `soc_fencei_irq` | a timer interrupt that arrives during `FENCE.I` reaches the handler |
| `pmp_cross` | a misaligned load or store that reaches past a permitted region faults |
| `pmp_fetch_cross` | a 32-bit instruction whose second half is not executable faults |
| `pmp_tor_lock` | a locked TOR entry also locks the address register below it |
| `pmp_warl` | `pmpcfg` keeps implemented bits only |
| `pmp_count` | PMP entries 8..15 do not exist and read 0 |
| `pmp_span_mtval` | when only the second word of a spanning access is not permitted, `mtval` points at that word |
| `amo_misaligned` | misaligned atomics trap (cause 4 or 6) and leave memory alone |
| `csr_unknown` | an access to a CSR that does not exist is illegal; CSRs without a function here read 0 |
| `csr_warl` | `mstatus` and `mie` keep implemented bits only |
| `soc_mstatus_mpp` | without User mode `mstatus.MPP` always reads Machine |
| `soc_irq_priority` | a pending software interrupt is taken before a timer interrupt |
| `socs_irq_umode` | machine interrupts are taken in User mode even if `mstatus.MIE` is 0 |
| `hint` | compressed HINT encodings (such as `c.slli` with a zero shift) are no-ops |
| `wfi_tw` | `WFI` in User mode traps when `mstatus.TW` is set, and only then |
| `zicntr` | `cycle` and `instret` can be read in Machine mode and are illegal in User mode |
| `mcycle_write` | `mcycle` and `mcycleh` are writable (this one passed before, too) |

Programs of `build.sh priv`, in pairs of a case and its control:

| Programs | Checks |
| :--- | :--- |
| `ustore_fault`, `ustore_ok` | store from User mode to a read-only and to a writable region |
| `uload_fault`, `uload_ok` | load from User mode without and with read permission |
| `ifetch_fault`, `ifetch_ok` | instruction fetch from a region without and with execute permission |
| `uamo_fault`, `uamo_ok` | `AMOSWAP.W` to a read-only and to a writable region |
| `ecall_u`, `ecall_m` | `ECALL` causes 8 and 11 |
| `ucsr_u`, `ucsr_m` | access to `mscratch` from User and from Machine mode |
| `mml_mexec`, `mml_mexec_off` | Machine-mode execution from a User rule with and without `mseccfg.MML` |
| `mml_uload`, `mml_uload_off` | User load from a Machine rule with and without `mseccfg.MML` |
| `mml_cfg` | write rules of `pmpcfg` and `RLB` under `MML` |
| `mtvec_mode` | `mtvec` mode bits read 0 |
| `exec_hit`, `exec_miss` | execute trigger at the PC and next to it |
| `store_hit`, `store_miss` | store trigger at the address and next to it |
| `udeleg`, `nodel` | `ECALL` delegated to User mode, and the same without delegation |

## 4. RISC-V architecture tests

RISC-V Architectural Certification Tests, `riscv-arch-test` commit `ff048d2`: self-checking programs with expected values from the Sail reference model 0.17.1. Run in simulation with Verilator 5.036.

| Group | Subject | Default | `SECURE=1` | Compact |
| :--- | :--- | :---: | :---: | :---: |
| `priv/Exceptions` | exception causes and trap values | 7 / 7 | 8 / 8 | 8 / 8 |
| `priv/Interrupts` | interrupt enable, pending, priority | 12 / 12 | 22 / 22 | 22 / 22 |
| `priv/PMP` | physical memory protection | — | 61 / 61 | — |
| `priv/Sm` | Machine-mode CSRs and instructions | 29 / 29 | 29 / 29 | 29 / 29 |
| `priv/U` | User mode | — | 9 / 9 | 9 / 9 |
| `rv32i/I` | base integer instructions | 39 / 39 | 39 / 39 | 39 / 39 |
| `rv32i/M` | multiply and divide | 8 / 8 | 8 / 8 | 8 / 8 |
| `rv32i/Zaamo` | atomic read-modify-write | 9 / 9 | 9 / 9 | 9 / 9 |
| `rv32i/Zalrsc` | `LR.W` and `SC.W` | 2 / 2 | 2 / 2 | 2 / 2 |
| `rv32i/Zba` | address generation | 3 / 3 | 3 / 3 | — |
| `rv32i/Zbb` | basic bit manipulation | 18 / 18 | 18 / 18 | — |
| `rv32i/Zbc` | carry-less multiply | 3 / 3 | 3 / 3 | — |
| `rv32i/Zbkc` | carry-less multiply for cryptography | 2 / 2 | 2 / 2 | — |
| `rv32i/Zbs` | single-bit instructions | 8 / 8 | 8 / 8 | — |
| `rv32i/Zca` | compressed instructions | 26 / 26 | 26 / 26 | 26 / 26 |
| `rv32i/Zcb` | additional compressed instructions | 11 / 11 | 11 / 11 | — |
| `rv32i/Zicntr` | counters | 2 / 2 | 2 / 2 | 2 / 2 |
| `rv32i/Zicond` | conditional zero | 2 / 2 | 2 / 2 | — |
| `rv32i/Zicsr` | CSR instructions | 6 / 6 | 6 / 6 | 6 / 6 |
| `rv32i/Zifencei` | instruction fence | 1 / 1 | 1 / 1 | 1 / 1 |
| `rv32i/Zmmul` | multiply | 4 / 4 | 4 / 4 | 4 / 4 |
| **Total** | | **192 / 192** | **273 / 273** | **165 / 165** |

Runner and configuration: `verif/act/` of the 5-SIPP-ESR repository, target `esr3`; top level [three_sipp_esr.sv](tests/certification/three_sipp_esr.sv); compact description [mkconfig_compact.py](tests/certification/mkconfig_compact.py).

## 5. Random programs

### Against Spike

Bench: [tests/spike](tests/spike/), Spike commit `7d673bd` linked as a library.

- **Programs:** arithmetic, bit manipulation, atomics, compressed code, branches, loops, calls, self-modified code, divides behind stalls, CSR accesses, traps, undefined codes; with User mode also `MPRV`, `TW`, PMP and Smepmp rules. Software, timer and external interrupts arrive at random times.
- **Compared for every instruction:** PC, encoding, register result, memory writes, privilege mode, `mstatus`, `mie`, `mtvec`, `mepc`, `mcause`, `mtval`, `mscratch`, and with PMP `pmpcfg`, `pmpaddr`, `mseccfg`. The whole memory is compared at the end of a program.

| Configuration | Seeds | Instructions | Below Machine mode | Traps | Interrupts |
| :--- | :--- | ---: | ---: | ---: | ---: |
| Default | 200001 to 200205 | 2,050,000 | 0 | 49,316 | 122,657 |
| `SECURE=1` | 200001 to 200235 | 2,110,221 | 78,641 | 89,826 | 124,842 |
| Compact | 200001 to 200205 | 2,050,000 | 175,301 | 70,521 | 123,248 |

Differences that the specification allows, with the number of occurrences:

| Rule | Default | `SECURE=1` | Compact |
| :--- | ---: | ---: | ---: |
| `SC.W` may fail after another store, atomic, trap or return | 1,107 | 265 | 776 |
| `marchid` is chosen by the implementation | 258 | 70 | 194 |
| `mcycle` counts clock cycles | 960 | 399 | 577 |
| `mip` shows the interrupt lines | 87 | 25 | 64 |
| misaligned atomic: misaligned exception or access fault | 5,883 | 3,495 | 4,729 |
| `mtval` = 0 for an illegal instruction | 1,442 | 790 | 2,511 |
| `mtvec` mode field: direct mode | 103 | 118 | 103 |
| misaligned access over two PMP rules, each word allowed | — | 3,775 | — |
| misaligned access, second word denied: `mtval` is the address of that word | — | 1,522 | — |

All 4,096 CSR addresses were also read in Machine mode and compared.

A longer run of the same bench on RTL `18a3d91`:

| Configuration | Instructions in complete blocks | Traps | Interrupts | Result |
| :--- | ---: | ---: | ---: | :--- |
| Default | 1,620,000,000 | 39,648,573 | 93,930,187 | 1,620 of 1,620 blocks without a difference |
| `SECURE=1` | 1,040,209,014 | 45,084,836 | 63,136,403 | 1,198 blocks without a difference, 62 stopped at the `mstatus.MPP` rule |
| Compact | 1,422,000,000 | 48,916,266 | 85,093,555 | 1,422 blocks without a difference, 155 stopped at the `mstatus.MPP` rule |

`mstatus.MPP` rule: after a write of an unsupported mode the core keeps the old value and Spike writes User mode; the specification allows both. With the rule of the core in Spike, all 217 stopped blocks ran to the end without a difference.

### Against the project's own model

Machine-mode programs of 10,000 or 5,000 instructions in lockstep with an instruction-set model written separately from the RTL. Divide sequences, long timer interrupts and undefined SYSTEM and MISC-MEM codes are frequent. An interrupt that is taken late counts as a mismatch.

| Configuration | Programs | Instructions | Traps | Interrupts | Mismatches |
| :--- | ---: | ---: | ---: | ---: | :---: |
| Default | 200 | 2,000,000 | 57,478 | 26,758 | 0 |
| `SECURE=1` | 200 | 2,000,000 | 56,795 | 29,523 | 0 |
| Compact | 200 | 2,000,000 | 69,878 | 25,741 | 0 |
| `SECURE=1`, `LOAD_STALL=0` | 200 | 1,000,000 | 28,331 | 14,235 | 0 |
| Compact with `NPMP=4` | 200 | 1,000,000 | 34,585 | 13,139 | 0 |

## 6. Upstream riscv-tests

Commit `d11abcf`, simulation with Verilator 5.036.

| Group | Programs | Default | `SECURE=1` | Compact |
| :--- | :---: | :---: | :---: | :---: |
| `rv32ui` | 43 | 43 | 43 | 43 |
| `rv32um` | 8 | 8 | 8 | 8 |
| `rv32ua` | 10 | 10 | 10 | 10 |
| `rv32uc` | 1 | 1 | 1 | 1 |
| `rv32mi` | 16 | 15 | 16 | 14 |
| `rv32uzba`, `rv32uzbb`, `rv32uzbc`, `rv32uzbs` | 32 | 32 | 32 | 0 |
| `rv32uzcb`, `rv32uzicond` | 3 | 3 | 3 | 0 |
| **Total** | **113** | **112** | **113** | **76** |

| Program | Configuration | Reason |
| :--- | :--- | :--- |
| `rv32mi-pmpaddr` | default, compact | tests the PMP registers |
| `rv32mi-breakpoint` | compact | tests the hardware triggers |
| `rv32uzba`, `rv32uzbb`, `rv32uzbc`, `rv32uzbs`, `rv32uzicond`, `rv32uzcb` | compact | test the bit-manipulation option |

## 7. Formal checks

### riscv-formal

`riscv-formal` commit `c992aa6`, OSS CAD Suite 2026-12-26, solver boolector. Bounded model checks from reset, for any program and any memory content within the depth. Software leaves the debug triggers and `mseccfg` unused; multiply and divide use the alternative operations of `riscv-formal`. With `SECURE=1` the instruction checks leave out an instruction that ends in a PMP access fault; the PMP proof below covers these.

| Checks | Default | `SECURE=1` | Compact |
| :--- | :---: | :---: | :---: |
| Consistency: `causal`, `cover`, `ill`, `pc_bwd`, `pc_fwd`, `reg`, `unique` | 7 / 7 | 7 / 7 | 7 / 7 |
| RV32IMC, one check per instruction | 70 / 70 | 70 / 70 | 70 / 70 |
| Bit manipulation, one check per instruction | 32 / 32 | 32 / 32 | — |
| `liveness`: the next instruction retires | 1 / 1 | 1 / 1 | 1 / 1 |
| **Total** | **110 / 110** | **110 / 110** | **78 / 78** |
| Depth in cycles | 10 | 12, consistency 14 | 12 |
| Depth of `liveness` | 24 | 29 | 26 |

With `SECURE=1`, `liveness` needs 29 cycles: the longest gap holds two divides, one of them replaced by an interrupt. At a depth of 28, on RTL `18a3d91`, the check failed; the run of the counterexample goes on after cycle 29.

### Proofs by induction

These hold for any program, any memory content and any number of cycles.

| Property | Configurations | Result | Files |
| :--- | :--- | :--- | :--- |
| The divider never starts while a finished result waits | 8, among them the three main ones | proven, k = 6 | [div_restart.sh](tests/formal/div_restart.sh) |
| PMP with `mseccfg` = 0: a denied fetch, load, store or atomic always traps with the right cause and never reaches the data bus; an allowed one raises no access fault | `SECURE=1` with 8 and with 2 entries | proven, k = 3 | [pmp_access.sh](tests/formal/pmp_access.sh) |
| After an interrupt has replaced an instruction, one instruction retires before the next interrupt (no debug trigger armed) | default, `SECURE=1`, compact | proven | [irq_once.sh](tests/formal/irq_once.sh) |
| Codes that resemble `ECALL`, `EBREAK`, `MRET`, `WFI`, a CSR instruction or a fence end in an illegal-instruction trap | default, `SECURE=1`, `SECURE=1` with `USER_TRAPS=1`, compact | proven, k = 2 | [undef_system.sh](tests/formal/undef_system.sh) |

## 8. FreeRTOS

Five stages on the simulated SoC, default and compact configuration, all pass. Details: [rtos/README.md](rtos/README.md).

| Stage | What it checks |
| :--- | :--- |
| 1. Demo | preemptive tick, queue order of 8 items, counting semaphore, preemption of a busy task; control: with the tick disabled the demo stalls after item 1 |
| 2. Smoke suite | task creation, priority preemption, `s0`–`s11` preserved across a task switch, queue order, semaphores, notifications, `vTaskDelay`, stack high-water mark, rejected oversized allocation, 40 yields |
| 3. Interrupts | timer counter, no early wake-up, software interrupt taken and cleared, notification from the handler, 10 software interrupts in a row while the tick runs |
| 4. Latency | cycles from interrupt request to handler and to the task, 20 samples of one scenario |
| 5. Stress | three tasks for 80 ticks, two of them share a mutex: 0 deadline misses; control: an overload is reported |

| Time in clock cycles, default configuration | Minimum | Maximum | Mean |
| :--- | :---: | :---: | :---: |
| Interrupt request to handler | 68 | 68 | 68 |
| Handler to woken task | 295 | 309 | 296 |
| Task execution | 262 | 266 | 263 |
| Request to end of the task | 625 | 643 | 628 |

## 9. Check of all instruction codes

The decode logic answers for one code after another; the answer (trap or accept) is compared with a reference made from the RISC-V opcode database for the extensions of the configuration. The reference was itself compared with Spike.

| Configuration | Mode | 32-bit codes | 16-bit codes | Differences |
| :--- | :--- | ---: | :---: | :---: |
| Default | Machine | 1,073,741,824 (all) | all | 0 |
| `SECURE=1` | Machine | 1,073,741,824 (all) | all | 0 |
| `SECURE=1` | User, `TW` = 0 and 1 | 33,554,432 (SYSTEM opcode) | all | 0 |
| Compact | Machine | 1,073,741,824 (all) | all | 0 |
| Compact | User, `TW` = 0 and 1 | 33,554,432 (SYSTEM opcode) | all | 0 |

Every code without an instruction traps, and every defined instruction and HINT is accepted.

The same check on the RTL before the fix (`07a4034`) finds 25,277,724 accepted codes without an instruction in the default configuration, 25,303,324 with `SECURE=1` and 25,276,700 in the compact one, all in the three groups of the last row of [section 14](#14-errors-found-and-fixed).

In addition, 232,619 codes were executed by a program on the unmodified default core, with a trap handler that reads `mcause`, `mtval` and `mepc`: all 16-bit codes, every `rd` and `rs1` value of `ECALL`, `EBREAK`, `MRET`, `SRET` and `WFI`, and about 180,000 random 32-bit codes. There were 0 differences.

## 10. Test bench quality

Single errors planted in a copy of the RTL ([plant.py](tests/spike/plant.py)), found by the comparison with Spike, 18 of 18:

| Name | Planted error | Configuration | First difference |
| :--- | :--- | :--- | :--- |
| `epc_irq` | `mepc` of an interrupt points one instruction too far | `SECURE=1` | seed 1, instruction 420 |
| `mprv` | `mstatus.MPRV` ignored | `SECURE=1` | seed 1, instruction 994 |
| `irq_prio` | timer interrupt before software interrupt | default | seed 1, instruction 337 |
| `tor_end` | TOR region one word too long | `SECURE=1` | seed 58, instruction 2,819 |
| `instret_trap` | trapping instructions counted as retired | default | seed 2, instruction 1,835 |
| `amo_max` | unsigned atomic minimum and maximum compare signed | compact | seed 2, instruction 968 |
| `tw` | `mstatus.TW` ignored | `SECURE=1` | seed 25, instruction 3,572 |
| `mul_sign` | sign of the second operand of `MULH` ignored | default | seed 1, instruction 200 |
| `mret_mpie` | `MRET` sets `MIE` instead of restoring it | compact | seed 1, instruction 88 |
| `div_keep` | divider starts again while a result waits | `SECURE=1` | seed 1, instruction 1,477 |
| `irq_late` | interrupt taken one instruction late | default | seed 1, instruction 1,860 |
| `stale_pmp` | PMP check with the rules before a CSR write | `SECURE=1` | seed 1, instruction 1,000 |
| `mtval_c` | `mtval` holds the expanded compressed instruction | compact | seed 1, instruction 1,469 |
| `irq_squash` | instruction replaced by an interrupt still completes | default | seed 1, instruction 233 |
| `fencei` | `FENCE.I` does not refetch | default | seed 1, instruction 163 |
| `sys_f3` | SYSTEM with `funct3` = 100 executed | default | seed 3, instruction 441 |
| `sys_fields` | `ECALL`, `EBREAK`, `MRET`, `WFI` with register fields executed | `SECURE=1` | seed 1, instruction 98 |
| `fence_f3` | MISC-MEM with `funct3` above 1 executed | compact | seed 4, instruction 776 |

| Test | Planted errors or control | Result |
| :--- | :--- | :--- |
| PMP proof | 19 errors: missing or wrong fault, wrong cause, bus access of a denied instruction, register or CSR written | 19 of 19 found |
| PMP proof | RTL before the fix in `18a3d91` | proof fails, as expected |
| Reserved-code proof | 2 errors: field check removed, `funct3` = 100 accepted | 2 of 2 found |
| Interrupt proof | a trap that leaves `mstatus.MIE` set | found |
| Divide proof | a run that asserts that no result ever waits, with PMP | fails, as expected |
| `build.sh zcb` | wrong expected value | reported |
| `build.sh trig`, `trigger`, `priv` | near-miss addresses, permitted accesses | no trigger and no fault, as expected |
| FreeRTOS stages 1 and 5 | tick disabled; overload | stall and deadline misses reported |

## 11. Board measurements

Digilent Arty A7-100T, code and data in on-chip block RAM, GCC 14.2.0, RTL `579c33a`. The programs time themselves with the cycle counter and report over the UART. All runs report correct operation; CoreMark checks its CRCs.

| Program | Configuration | Clock | Iterations | Cycles | Time | Per MHz | Total |
| :--- | :--- | :---: | ---: | ---: | :---: | :---: | :---: |
| CoreMark `rv32im` | default | 105 MHz | 5,250 | 1,398,052,746 | 13.3 s | 3.755 | 394.3 |
| CoreMark `rv32imc` | default | 105 MHz | 5,250 | 1,456,418,944 | 13.9 s | 3.605 | 378.5 |
| Dhrystone `rv32im` | default | 105 MHz | 1,000,000 | 330,000,089 | 3.1 s | 1.725 DMIPS | 181.1 DMIPS |
| CoreMark `rv32im` | compact | 110 MHz | 5,500 | 1,464,626,002 | 13.3 s | 3.755 | 413.1 |
| CoreMark `rv32imc` | compact | 110 MHz | 5,500 | 1,525,772,500 | 13.9 s | 3.605 | 396.5 |
| Dhrystone `rv32im` | compact | 110 MHz | 1,000,000 | 330,000,089 | 3.0 s | 1.725 DMIPS | 189.7 DMIPS |

CoreMark uses the unmodified EEMBC sources (MD5 checked by the build script), Dhrystone 2.1 is built without inlining.

Compiler flags:

- CoreMark: `-march=rv32im_zicsr` or `-march=rv32imc_zicsr`, `-mabi=ilp32 -O3 -funroll-all-loops -finline-limit=10000 --param max-inline-insns-auto=200 -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2`
- Dhrystone: `-march=rv32im_zicsr -mabi=ilp32 -O3 -fno-inline -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2`

## 12. FPGA implementation

Vivado 2023.2, `xc7a100tcsg324-1`, RTL `579c33a`, placed and routed with 0.4 ns of extra margin; the slack is given without it.

| | Default | Compact |
| :--- | :---: | :---: |
| Clock | 105 MHz | 110 MHz |
| Setup slack | +0.286 ns | +0.329 ns |
| Hold slack | +0.022 ns | +0.039 ns |
| LUTs, core | 5,225 | 2,969 |
| of these LUT RAM | 202 | 170 |
| Registers, core | 1,741 | 1,144 |
| DSP blocks | 4 | 4 |
| LUTs, benchmark design | 5,297 | 3,038 |
| Registers, benchmark design | 1,876 | 1,279 |
| Block RAM (36 Kb), benchmark design | 24 | 24 |

Area of each option: [docs/configuration.md](docs/configuration.md#area-by-option).

## 13. Tool versions

| Round | Verilator | RISC-V GCC | Tests | Result |
| :--- | :--- | :--- | :--- | :--- |
| Main round | 5.036 | 14.2.0 | everything in this report | as given above |
| Versions of the GitHub workflow image (Ubuntu 24.04) | 5.020 | 13.2.0 | the 12 regression entries, `make test`, FreeRTOS demo | all pass |

## 14. Errors found and fixed

| Error | Configurations | Found by | Fixed in |
| :--- | :--- | :--- | :--- |
| `C.LUI` with `rd` = `x0` was not a HINT; `FENCE.I` did not refetch; `EBREAK` did not write `mtval` | all | architecture tests | `95517b0` |
| Smepmp lockdown was stored but not enforced; atomics were not checked by the PMP | `SECURE=1` | tests added with the fix | `723476a` |
| Machine interrupts depended on `MIE` in User mode; interrupt priority; misaligned atomics; unknown CSRs; unimplemented bits of `mstatus`, `mie`, `pmpcfg`; `MPP` without User mode; `mtval` of a fault over two words | as applicable | random co-simulation or review | `e138d21` |
| A divide could return the result of the previous divide: an atomic, a divide with the shortest latency on a halfword boundary, then another divide | `SECURE=1`, from `2d6acdb` | formal check | `6326e65` |
| An interrupt enabled by a CSR write or `MRET` was taken one instruction late | all | comparison with Spike | `18a3d91` |
| An access or instruction over two words directly after a write to the PMP registers, `mseccfg` or `mstatus` had its first word checked with the old state | `SECURE=1`, from `2d6acdb` | comparison with Spike | `18a3d91` |
| `mtval` of an illegal instruction in load or store format held the data address if PMP denied it | `SECURE=1` | comparison with Spike | `18a3d91` |
| `mtval` of some illegal compressed instructions held the expanded form | compact | comparison with Spike | `18a3d91` |
| `ECALL`, `EBREAK`, `MRET`, `WFI` with `rd` or `rs1` not zero were executed; SYSTEM with `funct3` = 100 accessed a CSR; MISC-MEM with `funct3` 2 to 7 did nothing | all | check of the instruction codes | `579c33a` |

Each error since `e138d21` has a directed program ([section 3](#3-directed-tests)). The random generators now produce the sequences that showed the errors of `6326e65`, `18a3d91` and `579c33a`.

## 15. Reproducing the results

```bash
./run_tests.sh                                    # regression
./build.sh rtos-suite                             # FreeRTOS
bash tests/spike/run.sh <spike source> <spike build> <work dir> 200001 205 10000        # Spike, three configurations (SECURE=1: 235 seeds)
bash tests/spike/run.sh <spike source> <spike build> <work dir> 1 100 10000 plant       # planted bugs
bash tests/formal/div_restart.sh <work dir>       # proofs by induction
bash tests/formal/pmp_access.sh <work dir>
bash tests/formal/irq_once.sh <work dir>
bash tests/formal/undef_system.sh <work dir>
cd fpga/arty_bench && bash bench.sh -f 105        # CoreMark on the board
```

The architecture tests and `riscv-formal` run from `verif/act/` and `verif/formal/` of the 5-SIPP-ESR repository. Board options: [fpga/arty_bench](fpga/arty_bench/README.md).
