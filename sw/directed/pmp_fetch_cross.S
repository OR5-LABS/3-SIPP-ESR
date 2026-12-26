# A 32-bit instruction whose second half lies outside the executable region must
# raise an instruction access fault (cause 1).
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    # copy "lui a5,0x12345" to 0x1FFE: it occupies 0x1FFE..0x2001
    li   t1, 0x1FFE
    li   t2, 0x123457b7
    sh   t2, 0(t1)
    srli t2, t2, 16
    sh   t2, 2(t1)
    fence.i
    li   t0, (0x1000 >> 2) | (0x1000/8 - 1)
    csrw pmpaddr0, t0               # NAPOT 4 KB @ 0x1000, X
    li   t0, 0x1C
    csrw pmpcfg0, t0
    csrw mstatus, x0                # MPP = U
    csrw mepc, t1
    mret
    .align 2
handler:
    csrr t0, mcause
    li   t1, 1
    li   a0, 2
    bne  t0, t1, 1f
    csrr t0, mepc
    li   t1, 0x1FFE
    li   a0, 3
    bne  t0, t1, 1f
    li   a0, 1
1:  PASS_FAIL
