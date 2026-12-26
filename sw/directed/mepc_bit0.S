# mepc[0] is always zero (IALIGN=16).
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    li   t0, 0x12345677
    csrw mepc, t0
    csrr t1, mepc
    li   t2, 0x12345676
    li   a0, 2
    bne  t1, t2, 1f
    li   a0, 1
1:  PASS_FAIL
