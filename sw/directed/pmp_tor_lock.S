# A locked TOR entry also locks the pmpaddr register below it (its lower bound).
# Privileged spec: "If PMP entry i is locked and pmpicfg.A is set to TOR, writes to
# pmpaddr(i-1) are ignored."
    .section .text.init, "ax"
    .globl _start
_start:
    li   t0, 0x1000
    csrw pmpaddr0, t0
    li   t0, 0x2000
    csrw pmpaddr1, t0
    li   t0, 0x8900            # entry 1: L, TOR, R
    csrw pmpcfg0, t0
    li   t0, 0x1800            # try to move the lower bound of the locked region
    csrw pmpaddr0, t0
    csrr t1, pmpaddr0
    li   t2, 0x1000
    li   a0, 2
    bne  t1, t2, 1f
    li   a0, 1
1:  li   t0, 0x20000000
    sw   a0, 0(t0)
2:  j    2b
