# An interrupt that becomes pending while FENCE.I executes must reach the handler.
# The timer is armed with growing delays that sweep a run of FENCE.I instructions.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   s0, 0x02004000             # mtimecmp
    li   s1, 0x0200BFF8             # mtime
    li   s2, 0                      # interrupts seen
    li   s3, 1                      # delay
    li   s4, 64
    li   t0, 0x80
    csrw mie, t0
next:
    li   t0, -1
    sw   t0, 0(s0)
    sw   x0, 4(s0)
    csrsi mstatus, 8
    lw   t0, 0(s1)
    add  t0, t0, s3
    sw   t0, 0(s0)
    .rept 40
    fence.i
    .endr
    .rept 40
    nop
    .endr
    addi s3, s3, 1
    bne  s2, s3, chk                # s2 counts from 0: after n rounds s2 == n
chk:
    addi t0, s3, -1
    li   a0, 2
    bne  s2, t0, 1f                 # one interrupt per round
    blt  s3, s4, next
    li   a0, 1
1:  PASS_FAIL
    .align 2
handler:
    addi s2, s2, 1
    li   t1, -1
    sw   t1, 0(s0)                  # disarm
    mret
