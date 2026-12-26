# Test Results

Full pass/fail results for all verification suites. Recorded against **Verilator 5.020** and **RISC-V GCC 13.2**. The regression output is also captured in `tests/expected.txt` and checked by `./run_tests.sh`.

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
| `build.sh directed` | One program per bug found by random co-simulation or review (see below) | **22/22 PASS** |
| `build.sh debug` | JTAG DTM + Debug Module: halt, GPR and memory read/write, resume, and single-step; 60 halts at varying points of a divide loop lose no instruction | **PASS** |
| `build.sh priv` | 24 SECURE-mode directed tests: U-mode traps, PMP load/store/AMO/fetch faults, Smepmp MML, trigger breakpoints/watchpoints, user-trap delegation, `mtvec` base mode | **24/24 PASS** |
| `build.sh axi` | AXI4-Lite master bridge against a slave BFM, including SLVERR fault injection | **PASS** |
| `build.sh fpga` | FPGA SoC simulation: UART startup banner and LED blink sequence | **PASS** |

---

### Directed programs (`sw/directed/`)

Unless noted, each of these fails on an earlier revision of the core.

| Program | Checks |
| :--- | :--- |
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
| `pmp_count` | PMP entries 8..15 do not exist and read 0 |
| `pmp_span_mtval` | when only the second word of a spanning access is not permitted, `mtval` points at that word |
| `amo_misaligned` | misaligned atomics trap (cause 4 or 6) and leave memory alone |
| `csr_unknown` | an access to a CSR that does not exist is illegal; required but unused CSRs read 0 |
| `csr_warl` | `mstatus`, `mie` and `pmpcfg` keep implemented bits only |
| `soc_mstatus_mpp` | without User mode `mstatus.MPP` always reads Machine |
| `soc_irq_priority` | a pending software interrupt is taken before a timer interrupt |
| `socs_irq_umode` | machine interrupts are taken in User mode even if `mstatus.MIE` is 0 |
| `hint` | compressed HINT encodings (such as `c.slli` with a zero shift) are no-ops |
| `wfi_tw` | `WFI` in User mode traps when `mstatus.TW` is set, and only then |
| `zicntr` | `cycle` and `instret` can be read in Machine mode and are illegal in User mode |
| `mcycle_write` | `mcycle` and `mcycleh` are writable (this one passed before, too) |

---

## RISC-V Architectural Compliance

Recorded results of the official `riscv-arch-test` suite, obtained on the revision before the synchronous-memory pipeline and not rerun since. The suite and its runner are not in this repository.

| Suite | Scope | Tests | Result |
| :--- | :--- | :---: | :---: |
| **RV32I** | Base integer instructions: ALU, shifts, comparisons, branches, jumps, loads, stores | 38 | **38/38 PASS** |
| **RV32M** | Signed and unsigned multiply (`mul`, `mulh`, `mulhu`, `mulhsu`) and divide/remainder (`div`, `divu`, `rem`, `remu`) | 8 | **8/8 PASS** |
| **RV32C** | 16-bit compressed instructions, stack-pointer arithmetic, compressed loads/stores and jumps, reserved HINT encodings | 27 | **27/27 PASS** |
| **Zifencei** | Instruction-fetch fence (`FENCE.I`) — pipeline flush and refetch | 1 | **1/1 PASS** |
| **Privilege** | `ecall`, `ebreak` (with `mtval` PC capture), instruction misalignment (JAL, JALR, branches), hardware misaligned data accesses | 16 | **16/16 PASS** |
| **Total** | | **90** | **100% PASS** |

---

## RTOS Verification

Details: [`rtos/README.md`](rtos/README.md).

| Stage | What it checks | Result |
| :--- | :--- | :---: |
| **Stage 1: Baseline Demo** | Preemptive tick progression, producer/consumer queue ordering (items 1..8), counting semaphore, CPU-bound worker preemption. Negative control: disabling the timer interrupt stalls at item 1, proving preemption is load-bearing | **PASS** |
| **Stage 2: Smoke Suite** | Kernel init and multi-task creation, strict priority-based preemption, full register state preservation (`s0`–`s11` bit patterns preserved across context switches), queue FIFO and blocking, binary and counting semaphores, direct task notifications, `vTaskDelay` fidelity, stack high-water mark, safe heap limit rejection, 40 rapid ping-pong yields under asynchronous ticks | **PASS** |
| **Stage 3: Interrupts** | CLINT `mtime` hardware progression, timer wake accuracy, machine software interrupt (`MSIP`, `mcause 0x80000003`) vectoring and clearing, `vTaskNotifyGiveFromISR` task unblocking, 10 rapid competing interrupts under ticks without register or stack corruption | **PASS** |
| **Stage 4: Latency** | Cycle-accurate interrupt and scheduler latency over 20 iterations using the `mcycle` CSR. Interrupt latency: 63 cycles (min=max=63), on the earlier revision. Scheduler latency: 316–318 cycles (jitter=2). Results are written to `rtos/timing_results.json` | **PASS** |
| **Stage 5: Stress & RTA** | Three-task fixed-priority workload with shared priority-inheritance mutex: task 1 (period 10 ms), task 2 (period 25 ms), task 3 (continuous background). Positive run: 0 deadline misses. Negative control: injected overload reliably produces 3 deadline misses | **PASS** |
| **Platform: MEIP** | Machine External Interrupt (`irq_ext`) is tied to ground in the SoC wrapper — no PLIC instantiated | **SKIPPED** |

---

## Benchmark Results

Measured on a Digilent Arty A7-100T at 85 MHz (RTL commit `536f375`), code and data in on-chip block RAM, GCC 14.2.0.

| Benchmark | Per MHz | At 85 MHz | Previous revision, at 20 MHz |
| :--- | :---: | :---: | :---: |
| **CoreMark 1.0**, `rv32imc` | **3.605 CoreMark/MHz** | 306.4 CoreMark | 2.913 (58.3) |
| **CoreMark 1.0**, `rv32im` | **3.755 CoreMark/MHz** | 319.2 CoreMark | not measured |
| **Dhrystone 2.1**, `rv32im` (500,000 runs, no inlining) | **1.704 DMIPS/MHz** | 144.8 DMIPS | 1.659 (33.2) |

CoreMark ran 4,250 iterations (over 13 s) with the unmodified EEMBC sources.

Toolchain: GCC 14.2.0. Compiler flags:

- CoreMark (`rv32imc` row; the other row uses `-march=rv32im_zicsr`): `-march=rv32imc_zicsr -mabi=ilp32 -O3 -funroll-all-loops -finline-limit=10000 --param max-inline-insns-auto=200 -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2`
- Dhrystone 2.1: `-march=rv32im_zicsr -mabi=ilp32 -O3 -fno-inline -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2`


To reproduce, see [fpga/arty_bench/](fpga/arty_bench/). The privileged-architecture fixes made after `536f375` do not change the simulated scores (3.604 CoreMark/MHz for rv32imc, 1.704 DMIPS/MHz); the timing has not been re-run with them.
