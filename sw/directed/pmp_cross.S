# An access that is only partly inside a permitted region must fault.
# U-mode may read/write 0x80000000..0x800001FF; the word at 0x800001FE straddles the end.
    .option norvc                   # the handler steps over faulting instructions with +4
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   s1, 0                      # number of access faults seen
    li   t0, 0x11223344
    li   t1, 0x80000200
    sw   t0, 0(t1)                  # M-mode secret just past the region
    li   t0, (0x80000000 >> 2) | (0x200/8 - 1)
    csrw pmpaddr0, t0               # NAPOT 512 B data, RW
    li   t0, (0x00000000 >> 2) | (0x4000/8 - 1)
    csrw pmpaddr1, t0               # NAPOT 16 KB code, X
    li   t0, 0x1C1B
    csrw pmpcfg0, t0
    csrw mstatus, x0                # MPP = U
    la   t0, user
    csrw mepc, t0
    mret
user:
    li   a1, 0x800001FE
    lw   a2, 0(a1)                  # must fault: load, cause 5
    sw   x0, 0(a1)                  # must fault: store, cause 7
    lw   a3, -2(a1)                 # fully inside: must not fault
    ecall
    .align 2
handler:
    csrr t0, mcause
    li   t1, 8
    beq  t0, t1, finish
    addi s1, s1, 1
    csrr t0, mepc
    addi t0, t0, 4
    csrw mepc, t0
    mret
finish:
    li   a0, 2
    li   t0, 2
    bne  s1, t0, 1f                 # exactly the two straddling accesses fault
    li   t1, 0x80000200
    lw   t1, 0(t1)
    li   t0, 0x11223344
    bne  t1, t0, 1f                 # and the word outside was not modified
    li   a0, 1
1:  li   t0, 0x20000000
    sw   a0, 0(t0)
2:  j    2b
