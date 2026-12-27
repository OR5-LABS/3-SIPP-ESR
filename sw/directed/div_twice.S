# Two divides in a row, the first one on a halfword boundary directly behind an AMO and with
# the shortest latency. With PMP its result waits for the second fetch lookup; the divider must
# not start again meanwhile, or the second divide returns the result of the first.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    .option rvc
    li   s0, 0x80000000
    sw   x0, 0(s0)
    li   a1, 5
    li   a3, 100
    li   a4, 7
    li   t0, 14
    .align 2
    c.nop
    amoxor.w x0, a4, (s0)           # pc = 2 mod 4, and so is the divide
    div  a0, a1, x0                 # -1
    div  a2, a3, a4                 # 14
    mv   s1, a0
    li   a0, 2
    bne  a2, t0, 1f
    li   t1, -1
    li   a0, 3
    bne  s1, t1, 1f
    .align 2
    c.nop
    amoxor.w x0, a4, (s0)
    remu a5, a1, a3                 # 5 (quotient 0)
    divu a2, a3, a4                 # 14
    li   a0, 4
    bne  a2, t0, 1f
    li   a0, 5
    bne  a5, a1, 1f
    li   a0, 1
1:  PASS_FAIL
