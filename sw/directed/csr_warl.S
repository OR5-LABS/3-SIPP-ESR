# mstatus and mie keep implemented bits only (SECURE build).
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    li   t0, -1
    csrw mstatus, t0
    csrr t1, mstatus
    csrw mstatus, x0
    li   t2, 0x00221888             # TW, MPRV, MPP, MPIE, MIE
    li   a0, 2
    bne  t1, t2, 1f
    csrw mie, t0
    csrr t1, mie
    li   t2, 0x888
    li   a0, 3
    bne  t1, t2, 1f
    li   a0, 1
1:  PASS_FAIL
