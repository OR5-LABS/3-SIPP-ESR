# The timer interrupt line is high all the time and mie.MTIE = 1. Each round opens mstatus.MIE for exactly one
# instruction boundary. Privileged spec 3.1.9: the interrupt conditions "must also be evaluated immediately
# following the execution of an xRET instruction or an explicit write to a CSR on which these interrupt trap
# conditions expressly depend". So every round must take one interrupt.
.globl _start
_start: la t0, handler; csrw mtvec, t0; li t0, 0x80; csrw mie, t0
        li a0, 0; li a1, 0; li a2, 0; li s0, 100
1:      csrsi mstatus, 8           # test 1: enabled by a CSR write
        csrci mstatus, 8
        addi s0, s0, -1; bnez s0, 1b
        mv a1, a0; li a0, 0; li s0, 100
2:      la t0, 3f; csrw mepc, t0; li t0, 0x1880; csrs mstatus, t0
        mret                       # test 2: enabled by MRET (MPIE = 1)
3:      csrci mstatus, 8
        addi s0, s0, -1; bnez s0, 2b
        mv a2, a0; li a0, 0; li s0, 100
4:      csrsi mstatus, 8           # control: a window of two instructions
        nop
        csrci mstatus, 8
        addi s0, s0, -1; bnez s0, 4b
        li t0, 0x30000; sw a1, 0(t0); sw a2, 4(t0); sw a0, 8(t0); li t1, 1; sw t1, 12(t0)
5:      j 5b
.balign 4
handler: addi a0, a0, 1; li t1, 0x80; csrc mstatus, t1; mret     # returns with MIE = 0
