# minstret counts retired instructions only: a trapping ECALL does not retire.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    csrr s0, minstret               # counts itself after the read
    ecall
    csrr s1, minstret
    sub  s1, s1, s0                 # first csrr + 4 handler instructions
    li   t0, 5
    li   a0, 2
    bne  s1, t0, 1f
    li   a0, 1
1:  PASS_FAIL
    .align 2
handler:
    csrr t0, mepc
    addi t0, t0, 4
    csrw mepc, t0
    mret
