# An interrupt must be taken in a loop that contains nothing but a jump or a branch.
# mepc must be the loop itself.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   s0, 0x02004000             # mtimecmp
    li   s1, 0x0200BFF8             # mtime
    li   t0, 0x80
    csrw mie, t0
    .macro ROUND code
    li   s3, \code
    la   s4, 7f                     # expected mepc
    la   s5, 8f                     # where the handler returns to
    sw   x0, 4(s0)
    lw   t0, 0(s1)
    addi t0, t0, 40
    sw   t0, 0(s0)
    csrsi mstatus, 8
    .endm
    .option norvc
    ROUND 2
7:  j    7b
8:  ROUND 3
7:  beq  x0, x0, 7b
8:  ROUND 4
7:  jr   s4
8:  .option rvc
    ROUND 5
7:  c.j  7b
8:  li   a0, 1
    PASS_FAIL
    .align 2
handler:
    csrr t0, mepc
    li   t1, -1
    sw   t1, 0(s0)                  # disarm
    sw   t1, 4(s0)
    bne  t0, s4, bad
    csrw mepc, s5
    mret
bad:
    mv   a0, s3
    PASS_FAIL
