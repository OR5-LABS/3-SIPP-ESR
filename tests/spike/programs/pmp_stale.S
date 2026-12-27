# SECURE=1. A PMP rule is written, and the next instruction is an access that starts in the word that the rule
# now denies and ends in the next word, which is allowed. The access must fault. (M-mode, locked NA4 rules.)
.option norvc
.globl _start
_start: la t0, handler; csrw mtvec, t0; li a0, 0; li s1, 0x30066; li a5, 0xA5A5A5A5
        li t0, 0x30064 >> 2; csrw pmpaddr1, t0; li t0, 0x30074 >> 2; csrw pmpaddr2, t0; li t0, 0x30084 >> 2; csrw pmpaddr3, t0
        li t0, 0x9000; li t1, 0x900000; li t2, 0x90000000
        csrs pmpcfg0, t0
        lw a4, 0(s1)               # test 1: load at 0x30066
        mv a1, a0; li a0, 0
        csrs pmpcfg0, t1
        sw a5, 16(s1)              # test 2: store at 0x30076, first word protected
        mv a2, a0; li a0, 0
        csrs pmpcfg0, t2
        nop; nop
        sw a5, 32(s1)              # control: two instructions between the rule and the store at 0x30086
        li t0, 0x30000; sw a1, 0(t0); sw a2, 4(t0); sw a0, 8(t0); li t1, 1; sw t1, 12(t0)
1:      j 1b
.balign 4
handler: addi a0, a0, 1; csrr t3, mepc; addi t3, t3, 4; csrw mepc, t3; mret
