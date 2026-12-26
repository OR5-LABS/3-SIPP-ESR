# cycle and instret are read-only views of mcycle and minstret; mcounteren is hardwired
# to 0, so reading them in U-mode is an illegal instruction.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    csrr t1, minstret
    csrr t2, instret
    sub  t2, t2, t1
    li   t0, 1
    li   a0, 2
    bne  t2, t0, 1f
    csrr t1, mcycle
    csrr t2, cycle
    beq  t1, x0, 1f                 # both count
    bgeu t1, t2, 1f
    li   t0, -1
    csrw pmpaddr0, t0
    li   t0, 0x1F
    csrw pmpcfg0, t0
    csrw mstatus, x0
    la   t0, user
    csrw mepc, t0
    mret
user:
    csrr t1, cycle                  # must trap
    ecall
    .align 2
handler:
    csrr t0, mcause
    li   t1, 2
    li   a0, 3
    bne  t0, t1, 1f
    li   a0, 1
1:  PASS_FAIL
