# Misaligned atomics trap (LR cause 4, SC/AMO cause 6, mtval = address) and leave memory alone.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   s0, 0x80000001
    li   t0, 0x11223344
    sw   t0, -1(s0)
    li   s1, 0
    li   s2, 4
    .option norvc
    lr.w t1, (s0)
    li   s2, 6
    li   t2, 5
    amoadd.w t1, t2, (s0)
    sc.w t1, t2, (s0)
    li   a0, 2
    li   t0, 3
    bne  s1, t0, 1f
    li   a0, 3
    lw   t1, -1(s0)
    li   t0, 0x11223344
    bne  t1, t0, 1f
    li   a0, 1
1:  PASS_FAIL
    .option rvc
    .align 2
handler:
    csrr t0, mcause
    li   a0, 4
    bne  t0, s2, 1b
    csrr t0, mtval
    li   a0, 5
    bne  t0, s0, 1b
    addi s1, s1, 1
    csrr t0, mepc
    addi t0, t0, 4
    csrw mepc, t0
    mret
