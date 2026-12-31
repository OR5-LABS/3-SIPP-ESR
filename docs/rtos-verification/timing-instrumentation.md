# Timing Measurements: 3-SIPP-ESR Core

> This report describes the RTL of 2026-10-18 (added with `ef89234`). Results of the present RTL: [rtos/README.md](../../rtos/README.md), [tests.md](../../tests.md).

**Document Version:** 1.0
**Target Platform:** 3-SIPP-ESR (RV32IMAC + B, Zcb)
**Date:** 2026-10-18

---

## 1. Overview and Instrumentation Methodology

The times were measured by reading the RISC-V `mcycle` counter CSR in the test program.

In the 3-SIPP-ESR core, `mcycle` increments unconditionally on every clock cycle. Inline assembly macros read `mcycle` without a function call:
```c
static inline uint32_t get_cycle_count( void )
{
    uint32_t c;
    __asm__ volatile( "csrr %0, mcycle" : "=r"(c) );
    return c;
}
```

### 1.1 Measured Latency Decomposition
A real-time response to an event is divided into three phases:

$$R_{\text{total}} = T_{\text{irq}} + T_{\text{sched}} + C_{\text{task}}$$

Where:
* **Interrupt Latency ($T_{\text{irq}}$):** Cycles from the `mcycle` read just before the store that raises the software interrupt (`t_assert`) to the `mcycle` read at the start of the ISR handler (`t_isr_entry`).
  * Encompasses: current instruction commit + pipeline drain (1–3 cycles) + vector redirect to `mtvec` + FreeRTOS `portASM.S` register save to the stack.
* **Scheduler Latency ($T_{\text{sched}}$):** Cycles from `t_isr_entry` through the notification (`vTaskNotifyGiveFromISR`) to the first user instruction of the unblocked high-priority task (`t_task_start`).
  * Encompasses: `vTaskSwitchContext()` priority resolution + `portASM.S` context restore + `mret` instruction.
* **Task Execution Time ($C_{\text{task}}$):** Cycles consumed executing the task's algorithm (`t_task_end - t_task_start`).
* **End-to-End Response Time ($R_{\text{task}}$):** Time from the interrupt request to the end of the task's work ($t_{\text{task\_end}} - t_{\text{assert}}$).
* **Jitter ($\Delta$):** the maximum minus the minimum of the 20 samples.

---

## 2. Experimental Measurement Results

A 20-sample run of the test harness (`rtos/app/test_timing.c`) yielded the following cycle distributions:

| Metric | Minimum Observed (Cycles) | Maximum Observed (Cycles) | Mean $\mu$ (Cycles) | Jitter $\Delta$ (Cycles) |
|:---|:---:|:---:|:---:|:---:|
| **Interrupt Latency ($T_{\text{irq}}$)** | **63** | **63** | **63.0** | **0** |
| **Scheduler Latency ($T_{\text{sched}}$)** | **316** | **318** | **316.2** | **2** |
| **Task Execution Time ($C_{\text{task}}$)** | **293** | **300** | **293.4** | **7** |
| **End-to-End Response Time ($R_{\text{task}}$)** | **672** | **681** | **672.6** | **9** |

