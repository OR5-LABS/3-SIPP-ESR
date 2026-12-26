    .macro PASS_FAIL            # a0 = 1 pass, else fail code
    li   t0, 0x20000000
    sw   a0, 0(t0)
9:  j    9b
    .endm
