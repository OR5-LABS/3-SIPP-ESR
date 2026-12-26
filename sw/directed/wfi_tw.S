# mstatus.TW: WFI in U-mode is a no-op when TW=0 and an illegal instruction when TW=1.
    .option norvc
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   s1, 0                      # illegal-instruction traps seen
    li   t0, -1
    csrw pmpaddr0, t0
    li   t0, 0x1F
    csrw pmpcfg0, t0                # U-mode may access everything
    csrw mstatus, x0
    la   t0, user1
    csrw mepc, t0
    mret
user1:
    wfi                             # TW=0: must not trap
    ecall                           # M-mode sets TW and returns to user2
user2:
    wfi                             # TW=1: must trap
    ecall
    .option rvc
    .align 2
handler:
    csrr t0, mcause
    li   t1, 2
    bne  t0, t1, 1f
    addi s1, s1, 1
    slli s2, s2, 1
    ori  s2, s2, 1
    j    2f
1:  addi s3, s3, 1                  # ECALLs
    li   t1, 2
    beq  s3, t1, finish
    bnez s1, bad                    # the first WFI trapped
    li   t0, 1 << 21
    csrs mstatus, t0
2:  csrr t0, mepc
    addi t0, t0, 4
    csrw mepc, t0
    li   t0, 0x1800
    csrc mstatus, t0
    mret
finish:
    li   t0, 1
    bne  s1, t0, bad
    li   a0, 1
    j    3f
bad: li  a0, 2
3:  li   t0, 0x20000000
    sw   a0, 0(t0)
4:  j    4b
