// cm_start.S — bare-metal crt0 for CoreMark on the OR5 RV32IM cores.
// Copies initialised .data from its IMEM load address up into DRAM (the OR5
// data bus only accepts stores to DRAM), zeroes .bss, sets the stack to the top
// of DRAM, calls main(), then writes main()'s return value to tohost and spins.
    .section .text.init, "ax"
    .globl _start
_start:
    li   sp, 0x80008000        // top of 32 KB DRAM
    li   gp, 0

    // copy .data : IMEM (LMA) -> DRAM (VMA)
    la   t0, _data_lma
    la   t1, _data_start
    la   t2, _data_end
1:  bgeu t1, t2, 2f
    lw   t3, 0(t0)
    sw   t3, 0(t1)
    addi t0, t0, 4
    addi t1, t1, 4
    j    1b

    // zero .bss
2:  la   t1, _bss_start
    la   t2, _bss_end
3:  bgeu t1, t2, 4f
    sw   x0, 0(t1)
    addi t1, t1, 4
    j    3b

4:  call main
    li   t0, 0x20000000        // tohost
    sw   a0, 0(t0)
5:  j    5b
