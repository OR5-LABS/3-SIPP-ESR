# WFI must be legal in M-mode (it may complete at once).
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, bad
    csrw mtvec, t0
    wfi
    li   a0, 1
    PASS_FAIL
    .align 2
bad:
    li   a0, 2
    PASS_FAIL
