# An interrupt that is already pending is taken before the instruction after the CSR write or
# MRET that enables it, even if that instruction would disable it again (privileged spec, mip/mie).
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   t1, 0x02004000
    sw   x0, 0(t1)                  # mtimecmp = 0: the timer line stays high
    sw   x0, 4(t1)
    li   s2, 0                      # interrupts taken
    li   s3, 0                      # instructions that must not run
    li   a0, 2
    li   t0, 0x80
    csrw mie, t0
1:  csrr t0, mip
    andi t0, t0, 0x80
    beqz t0, 1b
    # 1: enabled by a write to mstatus
    la   s4, 2f                     # expected mepc
    la   s5, 3f                     # continue here
    csrsi mstatus, 8
2:  csrci mstatus, 8
    addi s3, s3, 1
3:  li   a0, 3
    # 2: enabled by MRET
    la   s4, 4f
    la   s5, 5f
    csrw mepc, s4
    li   t0, 0x1880                 # MPP = M, MPIE = 1, MIE = 0
    csrw mstatus, t0
    mret
4:  csrci mstatus, 8
    addi s3, s3, 1
5:  li   a0, 4
    # 3: enabled by a write to mie
    csrw mie, x0
    csrsi mstatus, 8
    la   s4, 6f
    la   s5, 7f
    li   t0, 0x80
    csrw mie, t0
6:  csrw mie, x0
    addi s3, s3, 1
7:  li   a0, 5
    # 4: WFI, a store and a divide in the window
    .macro WIN insn:vararg
    csrci mstatus, 8
    li   t0, 0x80
    csrw mie, t0
    la   s4, 8f
    la   s5, 9f
    csrsi mstatus, 8
8:  \insn
    csrci mstatus, 8
    addi s3, s3, 1
9:
    .endm
    li   s6, 0x80000000
    sw   x0, 0(s6)
    li   s7, 0
    li   s8, 7
    WIN  wfi
    WIN  sw s8, 0(s6)
    WIN  div s7, s8, s8
    WIN  ecall
    li   a0, 6
    lw   t0, 0(s6)                  # neither the store nor the divide took effect
    bnez t0, 1f
    bnez s7, 1f
    # 5: a disabled interrupt stays away
    li   a0, 7
    la   s4, bad
    csrci mstatus, 8
    li   t0, 0x80
    csrw mie, t0
    csrw mie, x0
    csrsi mstatus, 8
    nop
    csrci mstatus, 8
    csrw mie, t0
    nop
    nop
    li   a0, 8
    li   t0, 7
    bne  s2, t0, 1f
    bnez s3, 1f
    li   a0, 1
1:  PASS_FAIL
bad: j   bad
    .align 2
handler:
    csrr t1, mcause
    li   t2, 0x80000007
    bne  t1, t2, 1b
    csrr t1, mepc
    bne  t1, s4, 1b
    csrr t1, mtval
    bnez t1, 1b
    csrr t1, mstatus                # MPP = M, MPIE = 1, MIE = 0
    li   t2, 0x1888
    and  t1, t1, t2
    li   t2, 0x1880
    bne  t1, t2, 1b
    addi s2, s2, 1
    csrw mepc, s5
    csrc mstatus, t2                # return with MIE = 0
    li   t2, 0x1800
    csrs mstatus, t2
    mret
