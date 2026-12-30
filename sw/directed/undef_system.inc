# Body of undef_system.S (Machine and User mode) and soc_undef_system.S (Machine mode only).
# Each code must trap once as an illegal instruction, with the code in mtval and its address in
# mepc, and leave its register alone. The defined instructions must still do what they did.
    .include "common.inc"
    .option norvc
    .section .text.init, "ax"
    .globl _start
    .macro ONE cause, tval           # expects one trap at label 7
    li   s2, 0
    li   s4, \cause
    li   s5, \tval
    la   s3, 7f
    .endm
    .macro ONCE
    li   t0, 1
    bne  s2, t0, fail
    li   t0, 0x1234
    bne  ra, t0, fail
    .endm
    .macro UNDEF
    .irp code, 0x000000f3, 0x00008073, 0x000080f3, 0x001000f3, 0x00108073, 0x302000f3, 0x30208073, 0x105000f3, 0x10508073
    addi a0, a0, 1                   # ECALL, EBREAK, MRET, WFI with rd or rs1 not zero
    ONE  2, \code
7:  .word \code
    ONCE
    .endr
    .irp code, 0xc00040f3, 0xc020c073, 0x0000a00f, 0x0040a00f, 0x0000300f, 0x0000700f
    addi a0, a0, 1                   # SYSTEM with funct3 = 100, MISC-MEM with funct3 above 1
    ONE  2, \code
7:  .word \code
    ONCE
    .endr
    .endm
_start:
    la   t0, handler
    csrw mtvec, t0
    la   t0, fail
    csrw mepc, t0                    # where an executed MRET would go
    li   ra, 0x1234
    li   a0, 2                       # number of the case, reported if it fails
    UNDEF
    addi a0, a0, 1
    ONE  11, 0
7:  ecall
    ONCE
    addi a0, a0, 1
    ONE  3, 0
    mv   s5, s3                      # mtval of a breakpoint: its address
7:  ebreak
    ONCE
    addi a0, a0, 1
    ONE  3, 0
    mv   s5, s3
7:  .half 0x9002, 0x0001             # C.EBREAK, C.NOP (the handler skips both)
    ONCE
    addi a0, a0, 1
    li   s2, 0
    wfi
    fence
    fence.i
    .word 0x0ff0808f, 0x0010908f     # FENCE and FENCE.I ignore rd, rs1 and unused immediate bits
    bnez s2, fail
    .ifdef UMODE
    PMP_OPEN
    csrw mstatus, x0
    la   t0, user
    csrw mepc, t0
    mret
user:
    UNDEF
    addi a0, a0, 1
    ONE  8, 0
7:  ecall
    ONCE
    .endif
    li   a0, 1
    j    report
fail:
    addi a0, a0, 0x100
report:
    li   t6, 0x20000000
    sw   a0, 0(t6)
9:  j    9b
    .align 4
handler:
    csrr t5, mcause
    bne  t5, s4, fail
    csrr t5, mtval
    bne  t5, s5, fail
    csrr t5, mepc
    bne  t5, s3, fail
    addi s2, s2, 1
    addi t5, t5, 4
    csrw mepc, t5
    mret
