// programs/three_sipp_esr_cov.S — coverage closure stimulus for 3-SIPP-ESR
.section .text.init
.globl _start

_start:
    // 1. Trap setup
    la   t0, trap_handler
    csrw mtvec, t0

    // 2. CSR coverage — read and write all counters and IDs
    csrr t1, mcycle
    csrr t1, mcycleh
    csrr t1, minstret
    csrr t1, minstreth
    csrr t1, mvendorid
    csrr t1, marchid
    csrr t1, mhartid

    // Performance counters and event selectors
    csrr t1, 0xB03          // mhpmcounter3
    csrr t1, 0xB04          // mhpmcounter4
    csrr t1, 0xB05          // mhpmcounter5
    csrr t1, 0xB06          // mhpmcounter6
    csrr t1, 0xB83          // mhpmcounter3h
    csrr t1, 0xB84          // mhpmcounter4h
    csrr t1, 0xB85          // mhpmcounter5h
    csrr t1, 0xB86          // mhpmcounter6h

    li   t2, 1
    csrw 0x323, t2          // mhpmevent3
    li   t2, 2
    csrw 0x324, t2          // mhpmevent4
    li   t2, 3
    csrw 0x325, t2          // mhpmevent5
    li   t2, 4
    csrw 0x326, t2          // mhpmevent6

    li   t1, 0x12345678
    csrw mcause, t1
    csrw mtval, t1
    csrw mscratch, t1
    csrw mepc, t1

    // CSR bit manipulation instructions
    csrwi mscratch, 0x15
    csrsi mscratch, 0x08
    csrci mscratch, 0x04

    // 3. CLINT writes
    li   t2, 0x02000000
    li   t3, 1
    sw   t3, 0(t2)          // MSIP
    sw   x0, 0(t2)          // clear MSIP

    // 4. UART writes
    li   t2, 0x10000000
    li   t3, 0x41           // 'A'
    sw   t3, 0(t2)          // TX
    li   t3, 1
    sw   t3, 8(t2)          // baud div

    // 5. DRAM byte/halfword accesses
    li   t2, 0x80001000
    li   t3, 0xA5C3F012
    sw   t3, 0(t2)
    sb   t3, 4(t2)
    sh   t3, 6(t2)
    lb   t4, 4(t2)
    lbu  t4, 4(t2)
    lh   t4, 6(t2)
    lhu  t4, 6(t2)

    // 6. Multiplier / Divider corner cases
    li   t0, 0x80000000
    li   t1, -1
    div  t2, t0, t1         // overflow
    rem  t2, t0, t1
    div  t2, t0, x0         // div by zero
    divu t2, t0, x0
    rem  t2, t0, x0
    remu t2, t0, x0
    mulh t2, t0, t1
    mulhsu t2, t0, t1
    mulhu t2, t0, t1

    // 7. Traps: Illegal instructions
    la   s0, resume_1
    .word 0x00004073        // SYSTEM invalid funct3

resume_1:
    la   s0, resume_2
    .word 0x04005013        // OP-IMM invalid funct7

resume_2:
    la   s0, finish_pass
    .word 0x04000033        // OP invalid funct7

finish_pass:
    // Write 1 to tohost (0x20000000)
    li   t0, 0x20000000
    li   t1, 1
    sw   t1, 0(t0)

spin:
    j    spin

trap_handler:
    csrr t5, mepc
    addi t5, t5, 4
    csrw mepc, t5
    mret
