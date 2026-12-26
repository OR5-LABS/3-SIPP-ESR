# An access to a CSR that does not exist is an illegal instruction, read or write.
# CSRs the privileged spec requires read 0 even if they have no function.
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   s1, 0
    .option norvc
    csrr t1, 0x5C0
    csrr t1, 0x180                  # satp: no S-mode
    csrr t1, 0x7B0                  # dcsr: Debug Mode only
    csrw 0x015, x0
    csrr t1, 0x105                  # stvec
    li   a0, 2
    li   t0, 5
    bne  s1, t0, 1f
    li   s1, 0
    csrr t1, 0xF13                  # mimpid
    csrr t1, 0xF15                  # mconfigptr
    csrr t1, 0x310                  # mstatush
    csrr t1, 0xB1F                  # mhpmcounter31
    csrr t1, 0x33F                  # mhpmevent31
    li   a0, 3
    bnez s1, 1f
    li   a0, 1
1:  PASS_FAIL
    .option rvc
    .align 2
handler:
    csrr t0, mcause
    li   t1, 2
    li   a0, 4
    bne  t0, t1, 1b
    addi s1, s1, 1
    csrr t0, mepc
    addi t0, t0, 4
    csrw mepc, t0
    mret
