# In U-mode a machine interrupt is taken even though mstatus.MIE is 0.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   t0, -1
    csrw pmpaddr0, t0
    li   t0, 0x1F
    csrw pmpcfg0, t0                # U-mode may access everything
    li   t1, 0x02004000
    sw   x0, 4(t1)
    li   t2, 0x0200BFF8
    lw   t0, 0(t2)
    addi t0, t0, 60
    sw   t0, 0(t1)
    li   t0, 0x80
    csrw mie, t0
    csrw mstatus, x0                # MIE = 0, MPIE = 0, MPP = U
    la   t0, user
    csrw mepc, t0
    mret
user:
    li   t0, 200
1:  addi t0, t0, -1
    bnez t0, 1b
    ecall                           # reached only if the interrupt was not taken
    .align 2
handler:
    csrr t0, mcause
    li   t1, 0x80000007
    li   a0, 2
    bne  t0, t1, 1f
    li   a0, 1
1:  PASS_FAIL
