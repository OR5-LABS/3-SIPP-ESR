# When only the second word of a spanning access is not permitted, mtval points at it.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   s1, 0
    li   t0, (0x80000000 >> 2) | (0x1000/8 - 1)
    csrw pmpaddr0, t0               # NAPOT 4 KB data, RW
    li   t0, (0x00000000 >> 2) | (0x1000/8 - 1)
    csrw pmpaddr1, t0               # NAPOT 4 KB code, X
    li   t0, 0x1C1B
    csrw pmpcfg0, t0
    li   t1, 0xFFE                  # lui a5,0x12345 at 0xFFE..0x1001
    li   t2, 0x123457b7
    sh   t2, 0(t1)
    srli t2, t2, 16
    sh   t2, 2(t1)
    fence.i
    csrw mstatus, x0
    la   t0, user
    csrw mepc, t0
    mret
    .option norvc
user:
    li   a1, 0x80000FFE
    li   s2, 0x80001000             # expected mtval
    li   s3, 5
    lw   a2, 0(a1)
    li   s3, 7
    sw   a2, 0(a1)
    li   s2, 0x1000
    li   s3, 1
    li   s4, 1                      # last one
    li   t0, 0xFFE
    jr   t0
    .option rvc
    .align 2
handler:
    csrr t0, mcause
    li   a0, 2
    bne  t0, s3, 1f
    csrr t0, mtval
    li   a0, 3
    bne  t0, s2, 1f
    addi s1, s1, 1
    li   a0, 1
    li   t0, 3
    beq  s1, t0, 1f
    csrr t0, mepc
    addi t0, t0, 4
    csrw mepc, t0
    mret
1:  PASS_FAIL
