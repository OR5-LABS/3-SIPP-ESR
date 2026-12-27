# An access or instruction that spans two words, directly after a CSR write that changes the
# rules or the privilege: both words are checked with the new state. In each case only the first
# word is concerned, the second is always permitted (security bug found by comparing with Spike).
    .include "common.inc"
    .section .text.init, "ax"
    .globl _start
_start:
    la   t0, handler
    csrw mtvec, t0
    li   s1, 0x80000066             # spans 0x64 and 0x68
    li   s2, 0                      # faults
    li   a5, 0xA5A5A5A5
    li   s4, 0x800                  # MPRV = 1 << 17
    slli s4, s4, 6
    # MPRV accesses use the U rules: entry 3 allows everything, entries before it are the holes
    li   t0, -1
    csrw pmpaddr3, t0
    li   t0, 0x1F000000
    csrw pmpcfg0, t0
    li   t0, 0x80000064 >> 2
    csrw pmpaddr0, t0
    li   t0, 0x1800
    csrc mstatus, t0                # MPP = U
    .option norvc
    # 1: pmpcfg, load and store (as MPRV user access)
    li   t0, 0x10                   # entry 0: NA4, no permission
    csrs mstatus, s4
    csrs pmpcfg0, t0
    lw   a4, 0(s1)
    csrc pmpcfg0, t0
    nop
    csrs pmpcfg0, t0
    sw   a5, 0(s1)
    li   a0, 2
    li   t1, 2
    bne  s2, t1, 1f
    # 2: rule relaxed: no fault
    csrc pmpcfg0, t0
    lw   a4, 0(s1)
    li   a0, 3
    bne  s2, t1, 1f
    # 3: pmpaddr: the hole is moved under the access, and away again
    li   t2, 0x80000164 >> 2
    li   t3, 0x80000064 >> 2
    csrw pmpaddr0, t2
    csrs pmpcfg0, t0
    csrw pmpaddr0, t3
    lw   a4, 0(s1)
    csrw pmpaddr0, t2
    lw   a4, 0(s1)
    csrw pmpaddr0, t3
    li   a0, 4
    li   t1, 3
    bne  s2, t1, 1f
    # 4: MPRV off: no fault; on: fault
    csrc mstatus, s4
    lw   a4, 0(s1)
    csrs mstatus, s4
    lw   a4, 0(s1)
    csrc mstatus, s4
    li   a0, 5
    li   t1, 4
    bne  s2, t1, 1f
    # 5: MPP: with MPRV the access gets user rights from the write on
    li   t2, 0x1800
    csrs mstatus, t2
    csrs mstatus, s4
    csrc mstatus, t2
    lw   a4, 0(s1)
    csrc mstatus, s4
    li   a0, 6
    li   t1, 5
    bne  s2, t1, 1f
    # 6: mseccfg.MMWP: from the write on, M-mode needs a matching rule. Code and tohost are in
    # entry 2, the upper word of the access in entry 3, the lower one in none.
    li   s2, 0
    csrw pmpcfg0, x0
    csrw pmpaddr1, x0
    li   t2, 0x80000000 >> 2
    csrw pmpaddr2, t2
    li   t2, 0x80000068 >> 2
    csrw pmpaddr3, t2
    li   t2, 0x1B0F0000             # entry 3: NAPOT 8 bytes RW; entry 2: TOR RWX
    csrw pmpcfg0, t2
    lw   a4, 0(s1)
    li   a0, 7
    bnez s2, 1f
    csrwi 0x747, 2
    lw   a4, 0(s1)
    li   a0, 8
    li   t1, 1
    bne  s2, t1, 1f
    # 7: instruction fetch: a locked hole over the word that holds the first half of the next
    # instruction, which starts at 2 mod 4
    li   s2, 0
    li   t3, 0
    la   t2, span + 4
    srli t2, t2, 2
    csrw pmpaddr0, t2
    li   t2, 0x90                   # entry 0: L, NA4, no permission
    .option rvc
    .align 2
span: c.nop
    .option norvc
    csrs pmpcfg0, t2                # span + 2
    addi t3, t3, 1                  # span + 6: first half in the hole
    nop
    li   a0, 9
    li   t1, 1
    bne  s2, t1, 1f
    li   a0, 10
    bnez t3, 1f
    li   a0, 1
1:  PASS_FAIL
    .option rvc
    .align 2
    .option norvc
handler:                            # count, set MPP back to U, skip the instruction
    addi s2, s2, 1
    li   t5, 0x1800
    csrc mstatus, t5
    csrr t4, mepc
    addi t4, t4, 4
    jr   t4
