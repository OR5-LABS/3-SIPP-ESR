# ECALL, EBREAK, MRET and WFI with a register field that is not zero, SYSTEM with funct3 = 100 and
# MISC-MEM with funct3 above 1 do not exist: illegal instructions, in Machine and in User mode.
    .equ UMODE, 1
    .include "undef_system.inc"
