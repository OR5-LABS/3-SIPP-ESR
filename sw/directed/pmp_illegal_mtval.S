# An illegal instruction in load or store format whose address PMP denies: cause 2, and mtval is
# the instruction or 0, not the data address.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   s2, 0
    li   t0, 0x80000100 >> 2
    csrw pmpaddr0, t0
    li   t0, 0x90                   # locked NA4, no permission
    csrw pmpcfg0, t0
    li   a0, 1
    .option norvc
    li   a6, 0x80000100 + 1436
    li   s1, 0xa6483783             # ld a5, -1436(a6): RV64 only
    .word 0xa6483783
    li   a6, 0x80000100
    li   s1, 0x00f83023             # sd a5, 0(a6): RV64 only
    .word 0x00f83023
    li   t0, 2
    beq  s2, t0, 1f
    li   a0, 2
1:  PASS_FAIL
    .option rvc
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
    addi t0, t0, 4
    csrw mepc, t0
    mret
