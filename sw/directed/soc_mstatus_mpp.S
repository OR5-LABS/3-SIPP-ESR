# Without U-mode, mstatus.MPP is read-only M (11) and MPRV does not exist.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    csrr t1, mstatus
    li   t2, 0x1800
    li   a0, 2
    bne  t1, t2, 1f                 # value after reset
    li   t0, -1
    csrw mstatus, t0
    csrr t1, mstatus
    csrw mstatus, x0
    li   t2, 0x1888
    li   a0, 3
    bne  t1, t2, 1f
    li   a0, 1
1:  PASS_FAIL
