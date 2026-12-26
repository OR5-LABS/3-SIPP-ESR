# Software and timer interrupt pending together: software (cause 3) is taken first.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   t1, 0x02004000
    sw   x0, 0(t1)                  # mtimecmp = 0: timer pending
    sw   x0, 4(t1)
    li   t1, 0x02000000
    li   t0, 1
    sw   t0, 0(t1)                  # msip = 1
    li   t0, 0x88
    csrw mie, t0
1:  csrr t0, mip
    li   t1, 0x88
    bne  t0, t1, 1b                 # both pending
    csrsi mstatus, 8
    nop
    nop
    li   a0, 2
    PASS_FAIL
    .align 2
handler:
    csrr t0, mcause
    li   t1, 0x80000003
    li   a0, 3
    bne  t0, t1, 1f
    li   a0, 1
1:  PASS_FAIL
