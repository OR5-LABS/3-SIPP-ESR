# Only 8 PMP entries exist: the CSRs of entries 8..15 must read 0 after a write, so
# that software which probes for regions does not rely on ones that are never checked.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    li   t0, -1
    csrw pmpaddr7, t0
    csrr t1, pmpaddr7
    li   a0, 2
    beqz t1, 1f                     # entry 7 exists
    csrw pmpaddr8, t0
    csrr t1, pmpaddr8
    li   a0, 3
    bnez t1, 1f
    csrw pmpaddr15, t0
    csrr t1, pmpaddr15
    li   a0, 4
    bnez t1, 1f
    li   t0, 0x1F1F1F1F
    csrw pmpcfg2, t0
    csrr t1, pmpcfg2
    li   a0, 5
    bnez t1, 1f
    li   a0, 1
1:  PASS_FAIL
