# FreeRTOS on 3-SIPP-ESR: Tests and How to Run Them

This directory contains the Board Support Package (BSP), test applications and test runners for FreeRTOS on the **3-SIPP-ESR** 3-stage in-order RV32IMAC(+B, Zcb) RISC-V processor. The kernel and its RISC-V port are downloaded from the FreeRTOS repository on first use (current main branch). All tests run in simulation.

---

## 1. Quick Start: Reproducing Verification Tests

### Run the Entire Suite (Single Command)
To compile and run all five stages:

```bash
# From repository root:
./build.sh rtos-suite

# Or directly using Python:
python3 rtos/run_all.py
```

The run takes about 15 seconds.

### Run Individual Test Stages

Run stage 1 first: `run_rtos.py` also compiles the testbench that the other stages use.

```bash
# Stage 1: Baseline Demo + Negative Control (asserts tick is required)
bash rtos/build_rtos.sh demo
bash rtos/build_rtos.sh neg
python3 rtos/run_rtos.py

# Stage 2: 8-Phase Functional Smoke Test
bash rtos/build_rtos.sh smoke
python3 rtos/run_smoke.py

# Stage 3: Hardware Timer & Software Interrupt Integration
bash rtos/build_rtos.sh interrupt
python3 rtos/run_interrupt.py

# Stage 4: Latency & Response-Time Measurement
bash rtos/build_rtos.sh timing
python3 rtos/run_timing.py

# Stage 5: Stress Workload & Overload Check
bash rtos/build_rtos.sh stress
bash rtos/build_rtos.sh stress_neg
python3 rtos/run_stress.py
```

---

## 2. Summary of Tested Features

| Stage / Test Suite | Binary / App | What is Tested | Status |
|:---|:---|:---|:---:|
| **Stage 1: Baseline Demo** | `app/main.c`<br>`rtos.hex` | Preemptive tick progression, producer/consumer queue ordering (items 1..8), counting semaphore (8 takes), CPU-bound worker preemption witness. **Negative Control (`rtos_neg.hex`):** With the timer interrupt disabled the demo stalls at item 1. | **PASS** |
| **Stage 2: Smoke Suite** | `app/test_smoke.c`<br>`rtos_smoke.hex` | **8 Core Areas:**<br>1. Kernel initialization & multi-task creation.<br>2. Priority-based preemption.<br>3. Callee-saved registers `s0`–`s11` (bit patterns `0x11111111`..`0xCCCCCCCC`) preserved across a task switch by `vTaskDelay`.<br>4. Queue FIFO order (4 items).<br>5. Binary and counting semaphores, direct task notifications.<br>6. Timer tick progression; `vTaskDelay` does not return early.<br>7. Stack high-water mark and rejection of an oversized allocation (`pvPortMalloc(1MB) == NULL`).<br>8. Repeated context switching (40 ping-pong yields while the tick runs). | **PASS** |
| **Stage 3: Interrupts** | `app/test_interrupt.c`<br>`rtos_interrupt.hex` | CLINT `mtime` hardware progression, no early timer wake-up, Machine Software Interrupt (`MSIP`, cause `0x80000003`) vectoring and clearing, `vTaskNotifyGiveFromISR()` task unblocking, and 10 software interrupts in a row while the tick runs, each notification received. | **PASS** |
| **Stage 4: Timing** | `app/test_timing.c`<br>`rtos_timing.hex` | Interrupt, scheduler, task and end-to-end times in clock cycles, read from the `mcycle` CSR, 20 iterations of one scenario. | **PASS** |
| **Stage 5: Stress** | `app/test_stress.c`<br>`rtos_stress.hex` | Three fixed-priority tasks: task 1 (10 ms period), task 2 (25 ms period), task 3 (continuous background load). Tasks 1 and 2 share a priority-inheritance mutex. 80 ticks, 0 deadline misses. **Negative Control (`rtos_stress_neg.hex`):** An injected overload is reported as deadline misses. | **PASS** |

---

## 3. Measured Timing Characteristics

> Simulation of RTL `579c33a`: observed values from 20 samples of one scenario.

From Stage 4:

* **Interrupt Latency:** 68 cycles in all 20 samples.
  * From the `mcycle` read before the store that raises the interrupt to the first instructions of the handler: trap entry and the register save of the FreeRTOS port.
* **Scheduler Latency:** 295–309 cycles (mean 296).
  * `vTaskNotifyGiveFromISR()` + `vTaskSwitchContext()` + context restore + `mret`.
* **Task Execution Time:** 262–266 cycles (mean 263).
* **End-to-End Event Response:** 625–643 cycles (mean 628).

---

## 4. Hardware & Memory Configuration

* **SoC Memory Map:**
  * `0x0000_0000 - 0x0000_7FFF` (32 KB): **IMEM** (Code + Read-only data + Data load image `_data_lma`).
  * `0x0200_0000 - 0x0200_FFFF`: **CLINT** (`msip` at `0x0000`, `mtimecmp` at `0x4000`, `mtime` at `0xBFF8`).
  * `0x1000_0000 - 0x1000_000F`: **UART** (Console).
  * `0x2000_0000`: **tohost** (`1 = PASS`, `2 = FAIL`).
  * `0x8000_0000 - 0x8000_7FFF` (32 KB): **DRAM** (Runtime `.data`, `.bss`, stacks, FreeRTOS heap).
* **Tick Configuration ([`bsp/FreeRTOSConfig.h`](bsp/FreeRTOSConfig.h)):**
  * `configCPU_CLOCK_HZ`: `2000000UL`
  * `configTICK_RATE_HZ`: `1000` (Yields `2000 cycles / tick` in simulation).
  * `configTOTAL_HEAP_SIZE`: `16 * 1024` bytes.
  * `configCHECK_FOR_STACK_OVERFLOW`: `2` (Pattern-based checking).
  * `configUSE_MALLOC_FAILED_HOOK`: `1`.

---

## 5. Directory Structure & File Map

```text
rtos/
├── README.md                 # This documentation file
├── FreeRTOS-Kernel/          # Upstream FreeRTOS kernel, downloaded by build_rtos.sh (not in Git)
├── app/
│   ├── main.c                # Stage 1 baseline demo application
│   ├── test_smoke.c          # Stage 2 8-phase functional smoke test suite
│   ├── test_interrupt.c      # Stage 3 CLINT timer and MSIP interrupt test suite
│   ├── test_timing.c         # Stage 4 latency measurement
│   └── test_stress.c         # Stage 5 periodic stress workload and deadline monitor
├── bsp/
│   ├── FreeRTOSConfig.h      # Kernel configuration and enabled features
│   ├── bsp.h / bsp.c         # UART drivers, sim exit, assertion handlers, stack/heap hooks
│   ├── libc_stubs.c          # Freestanding libc stubs (memcpy, memset, memmove, memcmp, strncpy, strlen)
│   ├── stdlib.h / string.h   # Freestanding minimal headers for bare-metal compilers
│   ├── start.S               # Reset crt0, data copy (IMEM->DRAM), bss zero, mtvec setup
│   └── three_sipp_es.ld      # Linker script (IMEM @ 0x0, DRAM @ 0x80000000)
├── build/                    # Generated ELF, BIN, and HEX images (not in Git)
├── build_rtos.sh             # Multi-variant compilation driver
├── run_rtos.py               # Stage 1 demo runner & transcript assertions
├── run_smoke.py              # Stage 2 smoke test runner
├── run_interrupt.py          # Stage 3 interrupt test runner
├── run_timing.py             # Stage 4 timing runner & JSON generator
├── run_stress.py             # Stage 5 stress & negative control runner
└── run_all.py                # Runs all five stages
```

---

## 6. Reports of 2026-10-18

These reports describe the RTL of 2026-10-18, before the synchronous-memory pipeline:
* **Baseline Report:** [`docs/rtos-verification/baseline.md`](../docs/rtos-verification/baseline.md)
* **Interrupt Report:** [`docs/rtos-verification/timer-interrupt.md`](../docs/rtos-verification/timer-interrupt.md)
* **Timing Measurements:** [`docs/rtos-verification/timing-instrumentation.md`](../docs/rtos-verification/timing-instrumentation.md)
* **Stress Workload:** [`docs/rtos-verification/schedulability.md`](../docs/rtos-verification/schedulability.md)
* **Summary Report:** [`docs/rtos-verification/report.md`](../docs/rtos-verification/report.md)
