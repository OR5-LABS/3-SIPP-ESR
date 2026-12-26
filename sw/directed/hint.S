# Compressed HINT encodings execute as no-ops (unprivileged spec, "HINT instructions").
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   s0, 0x55
    li   ra, 0x66
    li   t0, 0x77
    .hword 0x0002                   # c.slli x0,0
    .hword 0x007e                   # c.slli x0,31
    .hword 0x0282                   # c.slli x5,0
    .hword 0x8401                   # c.srli s0,0
    .hword 0x6005                   # c.lui x0,1
    .hword 0x4005                   # c.li x0,1
    .hword 0x8016                   # c.mv x0,x5
    .hword 0x9016                   # c.add x0,x5
    .hword 0x0005                   # c.nop 1
    .hword 0x0081                   # c.addi x1,0
    li   a0, 2
    li   t1, 0x55
    bne  s0, t1, 1f
    li   t1, 0x66
    bne  ra, t1, 1f
    li   t1, 0x77
    bne  t0, t1, 1f
    li   a0, 1
1:  PASS_FAIL
    .align 2
handler:
    li   a0, 3
    PASS_FAIL
