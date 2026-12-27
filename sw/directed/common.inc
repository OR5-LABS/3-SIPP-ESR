    .macro PASS_FAIL            # a0 = 1 pass, else fail code
    li   t0, 0x20000000
    sw   a0, 0(t0)
9:  j    9b
    .endm
    .macro PMP_OPEN              # let U-mode access everything; a core without PMP traps here
    csrr t2, mtvec               # and is already open, so the trap just skips the writes
    la   t0, 8f
    csrw mtvec, t0
    li   t0, -1
    csrw pmpaddr0, t0
    li   t0, 0x1F
    csrw pmpcfg0, t0
    .align 2
8:  csrw mtvec, t2
    .endm
