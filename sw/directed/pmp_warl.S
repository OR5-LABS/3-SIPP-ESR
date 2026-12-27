# pmpcfg keeps implemented bits only.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    li   t0, 0x62                   # reserved bits 6:5, and W without R
    csrw pmpcfg0, t0
    csrr t1, pmpcfg0
    li   a0, 2
    bnez t1, 1f
    li   a0, 1
1:  PASS_FAIL
