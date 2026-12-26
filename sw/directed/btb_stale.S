# A jump is trained into the predictor, then replaced by an ordinary
# instruction (store + FENCE.I). The old prediction must not divert the new code.
    .include "common.inc"
    .option norvc
    .section .text.init, "ax"
    .globl _start
_start:
    li   s0, 6
1:  jal  ra, site                   # train: the jump at "site" is always taken
    addi s0, s0, -1
    bnez s0, 1b
    la   t0, site
    li   t1, 0x00148493             # addi s1, s1, 1
    sw   t1, 0(t0)
    fence.i
    li   s1, 0
    li   s2, 0
    jal  ra, site
    li   a0, 2
    li   t0, 1
    bne  s1, t0, 2f                 # the new instruction executed once
    li   a0, 3
    bne  s2, t0, 2f                 # and the one after it was not skipped
    li   a0, 1
2:  PASS_FAIL
    .align 4
site:
    j    over
    li   s2, 1
over:
    ret
