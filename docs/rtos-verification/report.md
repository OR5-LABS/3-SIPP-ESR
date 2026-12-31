# FreeRTOS & Real-Time Test Report

> This report describes the RTL of 2026-10-18 (added with `ef89234`). Results of the present RTL: [rtos/README.md](../../rtos/README.md), [tests.md](../../tests.md).

**Processor:** 3-SIPP-ESR (RV32IMAC + B, Zcb; 3-stage in-order pipeline)
**Date:** 2026-10-18
**Overall Result:** **PASS** (all 5 stages passed)

---

## 1. Executive Summary

This report summarises five stages of FreeRTOS tests on the **3-SIPP-ESR** processor core, all in simulation:
1. **FreeRTOS runs on the core.**
   The tests passed for preemptive scheduling driven by the CLINT timer interrupt, context switching (registers `s0`–`s11` checked), priority-based preemption, a queue, binary and counting semaphores, task notifications and the rejection of an oversized allocation.
2. **Measured times.**
   In 20 samples of one scenario the interrupt latency was 63 cycles and the scheduler latency 316 to 318 cycles, and one task set ran for 80 ticks without a deadline miss.

---

## 2. Verification Test Suite & Stage-by-Stage Results

All stages run with one command:
```bash
./build.sh rtos-suite
# Or directly:
python3 rtos/run_all.py
```

### 2.1 Stage Results Matrix

| Stage | Test Suite | Target Binary | What Was Tested | Status |
|:---|:---|:---|:---|:---:|
| **Stage 1** | Baseline FreeRTOS Demo & Negative Control | `rtos.hex` / `rtos_neg.hex` | Preemptive tick progression, producer/consumer queue ordering (1..8), 8 semaphore handoffs, worker preemption witness. **Negative control:** Without the timer tick the demo stalls after item 1. | **PASS** |
| **Stage 2** | RTOS Smoke Suite (8 Areas) | `rtos_smoke.hex` | Kernel initialization, multi-priority task execution, priority preemption, registers s0–s11 preserved across a context switch, queue FIFO ordering, binary/counting semaphores, task notifications, stack high-water mark, rejection of an oversized allocation (`pvPortMalloc(1MB) == NULL`), rapid task switching (40 ping-pong yields). | **PASS** |
| **Stage 3** | Timer & Interrupt Integration | `rtos_interrupt.hex` | CLINT `mtime` hardware counter progression, no early wake-up from `vTaskDelay` (6 delays of 5 ticks), `MSIP` software interrupt generation, trap cause `0x80000003` handling, `vTaskNotifyGiveFromISR()` unblocking, 10 software interrupts in a row while the tick runs. | **PASS** |
| **Stage 4** | Latency & Response-Time Instrumentation | `rtos_timing.hex` | Measurement in clock cycles of Interrupt Latency ($T_{\text{irq}}$), Scheduler Latency ($T_{\text{sched}}$), Task Computation ($C_{\text{task}}$), and End-to-End Response ($R_{\text{task}}$) over 20 iterations. | **PASS** |
| **Stage 5** | Stress Testing | `rtos_stress.hex` / `rtos_stress_neg.hex` | Fixed-priority preemptive workload ($\tau_1$: $T=10\text{ms}$, $\tau_2$: $T=25\text{ms}$, sharing a mutex; $\tau_3$: continuous background compute), 80 ticks. 0 deadline misses in positive run. **Negative control:** the injected overload was logged as 3 deadline misses. | **PASS** |

---

## 3. Timing Measurements

Using the RISC-V `mcycle` CSR, 20 consecutive cycle measurements were recorded under simulation (1 cycle = 1 clock):

| Metric | Min Observed (Cycles) | Max Observed (Cycles) | Mean $\mu$ (Cycles) | Jitter $\Delta$ (Cycles) |
|:---|:---:|:---:|:---:|:---:|
| **Interrupt Latency ($T_{\text{irq}}$)** | 63 | 63 | 63.0 | 0 |
| **Scheduler Latency ($T_{\text{sched}}$)** | 316 | 318 | 316.2 | 2 |
| **Task Execution Time ($C_{\text{task}}$)** | 293 | 300 | 293.4 | 7 |
| **End-to-End Response Time ($R_{\text{task}}$)** | 672 | 681 | 672.6 | 9 |

### 3.1 Timing Breakdown
1. **Interrupt Latency (63 cycles):**
   * Hardware: Instruction in Execute stage commits (1–2 cycles), pipeline flushes, redirects PC to `mtvec`.
   * Software: FreeRTOS `freertos_risc_v_trap_handler` saves the registers to the task stack, reads `mcause`, branches to interrupt handler.
   * From the store that raises the interrupt to the handler entry: 63 cycles in all 20 samples.
2. **Scheduler Latency (316–318 cycles):**
   * ISR unblocks target task via `vTaskNotifyGiveFromISR()`.
   * `vTaskSwitchContext()` resolves priority lists and updates `pxCurrentTCB`.
   * `portASM.S` restores the registers of the unblocked task and executes `mret`.
3. **Response-Time Jitter ($\le 9$ cycles):**
   * This is the spread of the 20 samples, with single-cycle memory.

---

## 4. Stress Run

The workload of stage 5 ran for 80 ticks: Task 1 with a period of 10 ms (20,000 cycles), Task 2 with 25 ms (50,000 cycles) and a continuous background task.

* **Positive run:** 8 releases of Task 1, 4 releases of Task 2, 0 deadline misses.
* **Negative control:** with the Task 1 workload raised to 3,500 iterations (about 35,000 cycles, above the 20,000-cycle deadline), the test harness detected **3 deadline misses**.

Details: [schedulability.md](schedulability.md).

---

## 5. Summary of Added and Modified Files

| File | Nature of Change | Purpose |
|:---|:---|:---|
| `docs/rtos-verification/baseline.md` | Added | Stage 1 baseline report establishing reproducible state |
| `docs/rtos-verification/timer-interrupt.md` | Added | Stage 3 report detailing interrupt hardware paths |
| `docs/rtos-verification/timing-instrumentation.md` | Added | Stage 4 latency breakdown and observed metrics |
| `docs/rtos-verification/schedulability.md` | Added | Stage 5 workload and stress run |
| `docs/rtos-verification/report.md` | Added | Summary report |
| `rtos/bsp/stdlib.h` | Added | Freestanding standard library header |
| `rtos/bsp/string.h` | Added | Freestanding string header |
| `rtos/bsp/libc_stubs.c` | Modified | Added `memcmp`, `strncpy`, `strlen` stubs |
| `rtos/bsp/FreeRTOSConfig.h` | Modified | Enabled stack overflow check (2), malloc hook (1), trace (1) |
| `rtos/bsp/bsp.c` | Modified | Implemented stack/heap hooks; made handlers weak |
| `rtos/build_rtos.sh` | Modified | Multi-variant compilation support (`smoke`, `interrupt`, `timing`, `stress`, `neg`) |
| `rtos/app/test_smoke.c` | Added | Stage 2 8-phase functional smoke test |
| `rtos/run_smoke.py` | Added | Stage 2 automated runner and test assertion checker |
| `rtos/app/test_interrupt.c` | Added | Stage 3 CLINT timer and MSIP interrupt test |
| `rtos/run_interrupt.py` | Added | Stage 3 automated runner |
| `rtos/app/test_timing.c` | Added | Stage 4 timing measurement app |
| `rtos/run_timing.py` | Added | Stage 4 automated runner & JSON extractor |
| `rtos/app/test_stress.c` | Added | Stage 5 multi-task stress & deadline monitor app |
| `rtos/run_stress.py` | Added | Stage 5 positive + negative control overload runner |
| `rtos/run_all.py` | Added | Stage 6 unified single-command runner |
| `build.sh` | Modified | Added `rtos-suite` target |
