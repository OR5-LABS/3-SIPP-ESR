# Verification

This page describes the tests that `build.sh` runs, all in simulation. The architecture
tests, the random comparisons with Spike and with the project's own model, and the formal
checks are listed with their results in
[tests.md](https://github.com/OR5-LABS/3-SIPP-ESR/blob/main/tests.md).

## Self-checking tests

Every testbench is self-checking. Most of them load a program, run it and take its
PASS/FAIL result from the `tohost` handshake. The
directed programs (privilege, PMP, Smepmp, triggers, user-trap delegation,
`Zcb`) mostly pair a positive test with a **load-bearing negative control** (for
example `ustore_fault` / `ustore_ok`), so a
check that silently stops working is caught.

## Golden co-simulation

`build.sh cosim` runs the smoke program on the RTL **and** on an independent
golden **RV32IM ISA model** (`tools/golden_rv32im.py`), comparing the committed
instruction stream retire-by-retire (PC, instruction, register writes). Any
divergence is reported at the first mismatching instruction. The smoke program is
short (142 instructions).

```
[cosim] MATCH — 142 retires identical.
```

## RVFI (RISC-V Formal Interface)

`build.sh rvfi` exposes an RVFI retirement port and checks trace
invariants over the smoke program: consecutive instruction order numbers, `x0` always zero,
PC continuity (each `pc_rdata` equals the previous `pc_wdata`), and no unknown
(X) bits in the retired instruction word.

## Debug-Module self-check

`build.sh debug` halts the core over the Debug Module, accesses GPRs,
CSRs and memory, resumes, checks that the program goes on, and single-steps one
instruction. Two more programs check that halts and single steps lose no divide result and
no interrupt.

## RTOS integration test

`build.sh rtos` boots a **FreeRTOS** image on the SoC and asserts a
multi-task transcript (queue + semaphore + preemptive timer tick), with a
negative control that disables the tick and confirms preemption is required.
