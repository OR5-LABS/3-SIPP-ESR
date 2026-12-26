# A multiply or divide directly after a misaligned load must use the whole loaded
# value, not the part that arrived with the first memory beat.
    .include "common.inc"
    .option norvc
    .section .text.init, "ax"
    .globl _start
_start:
    li   s0, 0x80000000
    li   t0, 0x44332211
    sw   t0, 0(s0)
    li   t0, 0x88776655
    sw   t0, 4(s0)
    li   s1, 1
    li   s2, 0x66554433             # word at offset 2
    lw   t1, 2(s0)
    mul  t2, t1, s1
    li   a0, 2
    bne  t2, s2, 1f
    lw   t1, 2(s0)
    divu t2, t1, s1
    li   a0, 3
    bne  t2, s2, 1f
    li   a0, 1
1:  PASS_FAIL
