# mstatus, mie and pmpcfg keep implemented bits only (SECURE build).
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
    li   t0, 0x62                   # reserved bits 6:5, and W without R
    csrw pmpcfg0, t0
    csrr t1, pmpcfg0
    li   a0, 4
    bnez t1, 1f
    li   a0, 1
1:  PASS_FAIL
