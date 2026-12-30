# Test Results

Full pass/fail results for all verification suites. Recorded with **Verilator 5.036** and **RISC-V GCC 14.2.0**. The regression output is also captured in `tests/expected.txt` and checked by `./run_tests.sh`.

---

## Test Summary

Every test run on the present core (RTL `579c33a`), unless a row names another commit. "Formal" means that the checked property holds for every program and memory content, up to the stated number of cycles, or without limit where it says proven.

| Test | Method | Result | Record |
| :--- | :--- | :--- | :--- |
| **Default configuration** |  |  |  |
| Smoke, co-simulation, trace, Zcb, triggers, debug, AXI bridge, FPGA top and 31 directed programs (`run_tests.sh`) | simulation | all entries pass |  |
| FreeRTOS, five stages | simulation | pass, negative controls caught | [README.md](rtos/README.md) |
| RISC-V architecture tests, `riscv-arch-test` `ff048d2`, Sail 0.17.1 | simulation | 192 of 192 | [certification_secure0.txt](tests/results/certification_secure0.txt) |
| Upstream `riscv-tests` `d11abcf` | simulation | 112 of 113 |  |
| Random Machine-mode programs in lockstep with an instruction-set model; divide sequences, long interrupts and undefined SYSTEM codes frequent | simulation | 2,000,000 instructions, 0 mismatches | [lockstep_579c33a.txt](tests/results/lockstep_579c33a.txt) |
| Random programs compared with Spike, traps and interrupts included | simulation | 2,050,000 instructions, no difference beyond those the specification allows | [spike_lockstep.txt](tests/results/spike_lockstep.txt) |
| `riscv-formal`: consistency, RV32IMC, bit manipulation, `liveness` | formal | 110 of 110 within 10 cycles (24 for `liveness`) | [formal_secure0.txt](tests/results/formal_secure0.txt) |
| At most one instruction is replaced by an interrupt before the next one retires, all three configurations (no debug trigger armed) | formal | proven for any number of cycles; the planted fault is found | [formal_irq_once.txt](tests/results/formal_irq_once.txt) |
| Instructions that only resemble `ECALL`, `EBREAK`, `MRET`, `WFI`, a CSR instruction or a fence end in an illegal-instruction trap, all three configurations | formal | proven for any number of cycles; 2 of 2 planted faults found | [formal_undef_system.txt](tests/results/formal_undef_system.txt) |
| All 2<sup>30</sup> 32-bit and all 16-bit instruction codes through the decode logic (in User mode the SYSTEM opcode), compared with a reference made from the instruction listings, all three configurations | simulation | no difference: every code without an instruction traps, every defined one is accepted (harness not in this repository) | [all_codes.txt](tests/results/all_codes.txt) |
| CoreMark and Dhrystone at 105 MHz | board | validated | [results](fpga/arty_bench/results/) |
| **`SECURE=1`** (User mode, 8-region PMP) |  |  |  |
| Privileged-architecture programs (`build.sh priv`) | simulation | 24 of 24 |  |
| RISC-V architecture tests | simulation | 273 of 273 | [certification_secure1.txt](tests/results/certification_secure1.txt) |
| Upstream `riscv-tests` | simulation | 113 of 113 |  |
| Random Machine-mode programs in lockstep; divide sequences, long interrupts and undefined SYSTEM codes frequent | simulation | 2,000,000 instructions, 0 mismatches | [lockstep_579c33a.txt](tests/results/lockstep_579c33a.txt) |
| Random Machine- and User-mode programs with PMP and Smepmp rules compared with Spike | simulation | 2,110,221 instructions, no difference beyond those the specification allows | [spike_lockstep.txt](tests/results/spike_lockstep.txt) |
| PMP access faults: denied accesses always trap with the right cause and never reach the bus (8 entries, `mseccfg` = 0) | formal | proven for any number of cycles; 19 of 19 planted faults found | [formal_pmp.txt](tests/results/formal_pmp.txt) |
| `riscv-formal`: consistency, RV32IMC, bit manipulation, `liveness` | formal | 110 of 110 within 12 to 14 cycles (29 for `liveness`; it failed at the former limit of 28, a longer legal delay, see the record) | [formal_secure1.txt](tests/results/formal_secure1.txt) |
| Divide handshake | formal | proven for any number of cycles | [formal_divide.txt](tests/results/formal_divide.txt) |
| **Compact configuration** |  |  |  |
| Smoke and 22 directed programs, FreeRTOS suite | simulation | all pass |  |
| RISC-V architecture tests | simulation | 165 of 165 | [certification_compact.txt](tests/results/certification_compact.txt) |
| Upstream `riscv-tests` | simulation | 76 pass; 37 test options it leaves out |  |
| Random Machine-mode programs in lockstep; divide sequences, long interrupts and undefined SYSTEM codes frequent | simulation | 2,000,000 instructions, 0 mismatches | [lockstep_579c33a.txt](tests/results/lockstep_579c33a.txt) |
| Random Machine- and User-mode programs compared with Spike | simulation | 2,050,000 instructions, no difference beyond those the specification allows | [spike_lockstep.txt](tests/results/spike_lockstep.txt) |
| Divide handshake | formal | proven for any number of cycles | [formal_divide.txt](tests/results/formal_divide.txt) |
| `riscv-formal`: consistency, RV32IMC, `liveness` | formal | 78 of 78 within 12 cycles (26 for `liveness`) | [formal_compact.txt](tests/results/formal_compact.txt) |
| CoreMark and Dhrystone at 110 MHz | board | validated | [compact](fpga/arty_bench/results/compact/) |

---

## Simulation & RTL Tests

| Test | What it checks | Result |
| :--- | :--- | :---: |
| `build.sh sim` | Smoke program: ALU operations, multiply/divide, branches, loads/stores, CSR access, trap handling | **PASS** |
| `build.sh cosim` | Smoke program (142 instructions) compared retire-by-retire against a golden RV32IM ISA model | **PASS** |
| `build.sh rvfi` | RISC-V Formal Interface trace invariants checked over the smoke program | **PASS** |
| `build.sh zcb` | All Zcb compressed instructions; negative control (corrupted expected value) fails with exit code 2 | **PASS** |
| `build.sh trig` | `Sdtrig` execute-match and store-match triggers: 4 tests covering hit and miss cases | **PASS** |
| `build.sh trigger` | Triggers that enter Debug Mode, armed over JTAG: PC breakpoint, store watchpoint, two near-miss negative controls | **PASS** |
| `build.sh compact` | Smoke program and 22 directed programs on the compact configuration (no PMP, debug, triggers or bit manipulation) | **PASS** |
| `build.sh directed` | One program per bug found by random co-simulation or review (see below) | **31/31 PASS** |
| `build.sh debug` | JTAG DTM + Debug Module: halt, GPR and memory read/write, resume, and single-step; 60 halts at varying points of a divide loop lose no instruction; halts and single steps lose no interrupt | **PASS** |
| `build.sh priv` | 24 SECURE-mode directed tests: U-mode traps, PMP load/store/AMO/fetch faults, Smepmp MML, trigger breakpoints/watchpoints, user-trap delegation, `mtvec` base mode | **24/24 PASS** |
| `build.sh axi` | AXI4-Lite master bridge against a slave BFM, including SLVERR fault injection | **PASS** |
| `build.sh fpga` | FPGA SoC simulation: UART startup banner and LED blink sequence | **PASS** |

---

### Directed programs (`sw/directed/`)

Unless noted, each of these fails on an earlier revision of the core.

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
| `csr_unknown` | an access to a CSR that does not exist is illegal; required but unused CSRs read 0 |
| `csr_warl` | `mstatus` and `mie` keep implemented bits only |
| `soc_mstatus_mpp` | without User mode `mstatus.MPP` always reads Machine |
| `soc_irq_priority` | a pending software interrupt is taken before a timer interrupt |
| `socs_irq_umode` | machine interrupts are taken in User mode even if `mstatus.MIE` is 0 |
| `hint` | compressed HINT encodings (such as `c.slli` with a zero shift) are no-ops |
| `wfi_tw` | `WFI` in User mode traps when `mstatus.TW` is set, and only then |
| `zicntr` | `cycle` and `instret` can be read in Machine mode and are illegal in User mode |
| `mcycle_write` | `mcycle` and `mcycleh` are writable (this one passed before, too) |

---

## Reserved codes that were executed

Before `579c33a` the decoder accepted three groups of reserved codes in all configurations. Each now raises an
illegal-instruction exception (cause 2, the instruction in `mtval`), as Spike does.

| Codes | What they did before |
| :--- | :--- |
| `ECALL`, `EBREAK`, `MRET`, `WFI` with `rd` or `rs1` not zero, for example `0x000000f3` | the same as the instruction they resemble |
| SYSTEM with `funct3` = 100 and bits 31:20 naming a CSR, for example `0x300040f3` | read the CSR into `rd`; with `rs1` not zero the value was also written back, which sets a running counter back |
| MISC-MEM with `funct3` 2 to 7, for example the cache-block instructions, which this core does not have | nothing |

The unprivileged specification leaves the behaviour of reserved codes open, so no program that uses defined
instructions was affected. But software that tries an instruction to find out whether it exists got a wrong answer. The earlier
random tests had never produced such codes; both generators do now, and find each of the three on the old RTL. The check
of the SYSTEM codes is one register bit, decided while the instruction is fetched, next to the check of the CSR address; the check
of the MISC-MEM codes is in the decoder.
`FENCE` and `FENCE.I` ignore their unused fields, as the specification asks.

---

## Interrupts, PMP and `mtval`: bugs found by comparing with Spike

Random programs compared with Spike showed four differences. All are fixed in `18a3d91`.

| Bug | Configurations | Affected commits |
| :--- | :--- | :--- |
| An interrupt that a CSR write or `MRET` enabled was taken one instruction late, and lost if that instruction disabled it again | all | all before the fix |
| **PMP bypass:** a load, store or instruction that spans two words, directly after a CSR write to the PMP registers, `mseccfg` or `mstatus`, had its first word checked with the state from before the write | `SECURE=1` | `2d6acdb` up to the fix |
| `mtval` of an illegal instruction in load or store format held the data address if PMP denied it | `SECURE=1` | before the fix |
| `mtval` of some illegal compressed instructions held the expanded 32-bit form | compact | before the fix |

Interrupts now replace the instruction that would run next, and `mepc` points at it. Each bug has a
directed test that fails on the old RTL. The project's own lockstep model had accepted late
interrupts; it now reports them, and finds the bug on the old RTL.

**Proof for the PMP** ([tests/formal/pmp_access.sh](tests/formal/pmp_access.sh)): the PMP rules are written
again from the privileged specification and compared with the core, by induction, for any program, any
rules, interrupts, triggers and debugger actions. A denied load, store, atomic or instruction fetch always
traps with the right cause, never reaches the data bus and changes nothing; an allowed one never raises an
access fault. The rules are those in force when the instruction executes, so the bug above cannot come
back. Not covered: Smepmp (`mseccfg` is assumed to be 0).

---

## Divide handshake with PMP: a bug found by a formal check

In commits `2d6acdb` to `ddb57ca`, a `SECURE=1` build could return the result of the previous divide. An atomic,
directly followed by a divide on a halfword boundary with the shortest latency (division by
zero or quotient 0), directly followed by another divide: the first result had to wait for the
second PMP lookup of the instruction fetch, and the divider started once more. Two million
random instructions had not produced this sequence.

- **Fix:** the divider does not start while a finished result is waiting.
- **Proof** ([tests/formal/div_restart.sh](tests/formal/div_restart.sh)): by induction, for any program
  and any length, the divider never starts while a result waits; and without PMP a result never
  has to wait, so the default and compact configurations were not affected. This covers the
  handshake, not the divide arithmetic. Log, with the bounded riscv-formal divide checks:
  [formal_divide.txt](tests/results/formal_divide.txt).
- **Unchanged hardware:** the Vivado netlists of the default and compact configurations were
  identical before and after this fix (`6326e65`).
- **Lockstep:** the random generator now produces divide sequences like this one often. It finds
  the bug on the old RTL within the first seeds; on the fixed RTL 2,000,000 instructions
  match in each of the `SECURE=1`, default and compact configurations.

---

## RISC-V Architectural Certification Tests

The RISC-V Architectural Certification Tests (`riscv-arch-test` commit `ff048d2`, the successor
of the riscof suite) are self-checking programs whose expected values come from the Sail
reference model (0.17.1). Run in simulation (Verilator 5.036) on RTL commit `579c33a`.

| Configuration | Result | Per group |
| :--- | :---: | :--- |
| `SECURE=0` (Machine mode only) | **192/192 PASS** | [certification_secure0.txt](tests/results/certification_secure0.txt) |
| `SECURE=1` (Machine + User mode, 8 PMP regions) | **273/273 PASS** | [certification_secure1.txt](tests/results/certification_secure1.txt) |
| Compact (RV32IMAC, Machine + User mode, no PMP) | **165/165 PASS** | [certification_compact.txt](tests/results/certification_compact.txt) |

These are directed tests, not a full verification, and this is our own run, not a certificate.
Smepmp, the debug triggers and external debug have no tests in the suite. The runner and the
declared configuration are kept in the 5-SIPP-ESR repository (`verif/act/`, target `esr3`); the
matching top level is [tests/certification/three_sipp_esr.sv](tests/certification/three_sipp_esr.sv).
The compact configuration was tested separately; its description is made by
[mkconfig_compact.py](tests/certification/mkconfig_compact.py). It does not declare `Zcb`: `c.sext.b`,
`c.sext.h` and `c.zext.h` need `Zbb`, which it leaves out.

---

## RTOS Verification

Details: [`rtos/README.md`](rtos/README.md).

| Stage | What it checks | Result |
| :--- | :--- | :---: |
| **Stage 1: Baseline Demo** | Preemptive tick progression, producer/consumer queue ordering (items 1..8), counting semaphore, CPU-bound worker preemption. Negative control: disabling the timer interrupt stalls at item 1, proving preemption is load-bearing | **PASS** |
| **Stage 2: Smoke Suite** | Kernel init and multi-task creation, strict priority-based preemption, full register state preservation (`s0`–`s11` bit patterns preserved across context switches), queue FIFO and blocking, binary and counting semaphores, direct task notifications, `vTaskDelay` fidelity, stack high-water mark, safe heap limit rejection, 40 rapid ping-pong yields under asynchronous ticks | **PASS** |
| **Stage 3: Interrupts** | CLINT `mtime` hardware progression, timer wake accuracy, machine software interrupt (`MSIP`, `mcause 0x80000003`) vectoring and clearing, `vTaskNotifyGiveFromISR` task unblocking, 10 rapid competing interrupts under ticks without register or stack corruption | **PASS** |
| **Stage 4: Latency** | Cycle-accurate interrupt and scheduler latency over 20 iterations using the `mcycle` CSR. Interrupt latency: 68 cycles in all 20 samples. Scheduler latency: 295–309 cycles. Observed values, not a worst-case bound. Results are written to `rtos/timing_results.json` | **PASS** |
| **Stage 5: Stress & RTA** | Three-task fixed-priority workload with shared priority-inheritance mutex: task 1 (period 10 ms), task 2 (period 25 ms), task 3 (continuous background). Positive run: 0 deadline misses. Negative control: injected overload reliably produces 3 deadline misses | **PASS** |
| **Platform: MEIP** | Machine External Interrupt (`irq_ext`) is tied to ground in the SoC wrapper — no PLIC instantiated | **SKIPPED** |

---

## Benchmark Results

Measured on a Digilent Arty A7-100T at 105 MHz (RTL commit `579c33a`), code and data in on-chip block RAM, GCC 14.2.0.

| Benchmark | Per MHz | At 105 MHz |
| :--- | :---: | :---: |
| **CoreMark 1.0**, `rv32imc` | **3.605 CoreMark/MHz** | 378.5 CoreMark |
| **CoreMark 1.0**, `rv32im` | **3.755 CoreMark/MHz** | 394.3 CoreMark |
| **Dhrystone 2.1** (1,000,000 runs, no inlining) | **1.725 DMIPS/MHz** | 181.1 DMIPS |

CoreMark ran 5,250 iterations (13.3 s) with the unmodified EEMBC sources.

Toolchain: GCC 14.2.0. Compiler flags:

- CoreMark (`rv32imc` row; the other row uses `-march=rv32im_zicsr`): `-march=rv32imc_zicsr -mabi=ilp32 -O3 -funroll-all-loops -finline-limit=10000 --param max-inline-insns-auto=200 -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2`
- Dhrystone 2.1: `-march=rv32im_zicsr -mabi=ilp32 -O3 -fno-inline -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2`


To reproduce, see [fpga/arty_bench/](fpga/arty_bench/).
