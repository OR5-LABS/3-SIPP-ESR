# MRET to U-mode with a pending interrupt: taken before the first user instruction, although
# mstatus.MIE is 0; MPP = U.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    PMP_OPEN
    la   t0, handler
    csrw mtvec, t0
    li   t1, 0x02004000
    sw   x0, 0(t1)
    sw   x0, 4(t1)
    li   s3, 0
    csrw mstatus, x0
    li   t0, 0x80
    csrw mie, t0
    la   s4, user
    csrw mepc, s4
    mret
user:
    li   s3, 1                      # must not run
    ecall
    .align 2
handler:
    li   a0, 2
    csrr t0, mcause
    li   t1, 0x80000007
    bne  t0, t1, 1f
    li   a0, 3
    csrr t0, mepc
    bne  t0, s4, 1f
    li   a0, 4
    bnez s3, 1f
    li   a0, 5
    csrr t0, mstatus
    li   t1, 0x1800
    and  t0, t0, t1
    bnez t0, 1f
    li   a0, 1
1:  PASS_FAIL
