# mcycle and mcycleh are writable.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    li   t0, 0x1234
    csrw mcycleh, t0
    csrr t1, mcycleh
    li   a0, 2
    bne  t1, t0, 1f
    li   t0, 0x01000000
    csrw mcycle, t0
    csrr t1, mcycle
    sub  t1, t1, t0
    li   t2, 16
    li   a0, 3
    bgeu t1, t2, 1f
    li   a0, 1
1:  PASS_FAIL
