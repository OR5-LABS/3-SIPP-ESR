# mtval after an illegal compressed instruction is 0 or its 16 bits, never the expanded form.
# c.zext.h and c.sext.b are legal only with Zbb; 0x9C01 (RV64 only) is reserved in every configuration.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   a0, 1
    li   s2, 0
    li   a3, 0
    li   s1, 0x9ee5                 # c.sext.b a3
    .hword 0x9ee5
    li   s1, 0x9ee9                 # c.zext.h a3
    .hword 0x9ee9
    li   s1, 0x9c01                 # reserved
    .hword 0x9c01
    li   t0, 1
    bgeu s2, t0, 1f
    li   a0, 2                      # the reserved one has to trap
1:  PASS_FAIL
    .align 2
handler:
    addi s2, s2, 1
    csrr t0, mcause
    li   t1, 2
    beq  t0, t1, 2f
    li   a0, 3
2:  csrr t0, mtval
    beqz t0, 3f
    beq  t0, s1, 3f
    li   a0, 4
3:  csrr t0, mepc
    addi t0, t0, 2
    csrw mepc, t0
    mret
