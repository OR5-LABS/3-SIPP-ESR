# Stress Workload and Deadline Test: 3-SIPP-ESR Core

> This report describes the RTL of 2026-10-18 (added with `ef89234`). Results of the present RTL: [rtos/README.md](../../rtos/README.md), [tests.md](../../tests.md).

**Document Version:** 1.0
**Target Platform:** 3-SIPP-ESR Core + FreeRTOS Preemptive Kernel
**Date:** 2026-10-18

---

## 1. Workload

Three fixed-priority tasks under the preemptive FreeRTOS scheduler, with a 1 ms tick (2,000 cycles):

| Task | Priority | Period | Deadline | Role |
|:---|:---:|:---:|:---:|:---|
| **$\tau_1$ (High)** | 3 | 10 ms (20,000 cycles) | 10 ms | Periodic task, 50 loop iterations while holding the shared mutex |
| **$\tau_2$ (Med)** | 2 | 25 ms (50,000 cycles) | 25 ms | Periodic task, 100 loop iterations while holding the shared mutex |
| **$\tau_3$ (Low)** | 1 | — | — | Background load that never yields |

---

## 2. Stress Run & Negative Control

This task set was run for 80 ticks in the Verilator simulation (`rtos/run_stress.py`). The run counts deadline misses:

1. **Positive Stress Run (`rtos_stress.hex`):**
   * High-priority Task 1 executed 8 periodic releases ($T=10\text{ ms}$).
   * Medium-priority Task 2 executed 4 periodic releases ($T=25\text{ ms}$).
   * Low-priority Task 3 executed continuous background compute loops (508 loops completed).
   * Tasks 1 and 2 took and released the shared mutex.
   * **Observed Deadline Misses:** **0**.
2. **Negative Control Verification (`rtos_stress_neg.hex`):**
   * Task 1 critical section workload was artificially increased to $3500$ iterations ($\approx 35000\text{ cycles}$, exceeding $D_1 = 20000\text{ cycles}$).
   * Injected Overload result: The harness detected and logged **3 deadline violations**, so an overload of this size is detected.
