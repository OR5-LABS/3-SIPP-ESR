/* coremark.ld — OR5 bare-metal layout for CoreMark.
   Unlike link.ld, CoreMark has initialised .data (seed volatiles etc.), and the
   OR5 data bus DROPS stores to low IMEM addresses (only DRAM/CLINT/tohost are
   writable). So .data gets VMA in DRAM but LMA in IMEM (loaded from the hex), and
   cm_start.S copies it up at boot. .rodata stays in IMEM (low-address *reads* work).
   .bss + stack live in DRAM (also zeroed by the testbench at reset). */
OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY {
  IMEM (rx)  : ORIGIN = 0x00000000, LENGTH = 64K
  DRAM (rw)  : ORIGIN = 0x80000000, LENGTH = 32K
}

SECTIONS {
  .text : {
    KEEP(*(.text.init))
    *(.text*)
    *(.rodata*)
    *(.srodata*)
    . = ALIGN(4);
  } > IMEM

  .data : {
    . = ALIGN(4);
    _data_start = .;
    *(.data*)
    *(.sdata*)
    . = ALIGN(4);
    _data_end = .;
  } > DRAM AT > IMEM
  _data_lma = LOADADDR(.data);

  .bss (NOLOAD) : {
    . = ALIGN(4);
    _bss_start = .;
    *(.sbss*)
    *(.bss*)
    *(COMMON)
    . = ALIGN(4);
    _bss_end = .;
  } > DRAM

  _end = .;
}
