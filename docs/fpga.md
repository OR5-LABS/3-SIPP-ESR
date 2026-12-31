# FPGA Bring-up

The `fpga/` directory contains a small FPGA SoC around 3-SIPP-ESR with board constraints,
and a separate benchmark design. All published board results come from the benchmark
design, [fpga/arty_bench/](https://github.com/OR5-LABS/3-SIPP-ESR/tree/main/fpga/arty_bench).

## What's included

```
fpga/
├── three_sipp_es_fpga.sv        FPGA SoC (core, RAM, CLINT, UART, LEDs)
├── three_sipp_es_reset_sync.sv  reset synchroniser
├── tb_three_sipp_es_fpga.sv     simulation testbench (UART banner + LED blink)
├── arty_a7/                     Digilent Arty A7-100T: top level, build script, XDC
└── arty_bench/                  benchmark design with CoreMark, Dhrystone
```

## Simulating the FPGA SoC

Before touching hardware you can run the FPGA SoC in simulation — it boots a
small firmware image that prints a UART banner and blinks an LED:

```bash
./build.sh fpga
```

## Building for a board

`arty_a7/` has a file list (`*.f`), a build script (`*.tcl`) and a constraints file
(`*.xdc`). The script needs `sw/firmware.mem`, which `build.sh fpga` or
`sw/build_fpga_hello.sh` creates. With Vivado on your `PATH`:

```bash
cd fpga/arty_a7
vivado -mode batch -source three_sipp_es_arty_a7.tcl
```

The core clock is 50 MHz by default (`CLK_MHZ`). The timing report is
`build/timing.rpt`; check it before programming the board. The design connects the UART to the board's USB-UART
(115200 baud) and the lower four bits of the LED register to LEDs. A serial terminal shows
the banner.

## Firmware

The bring-up firmware lives in [`sw/`](https://github.com/OR5-LABS/3-SIPP-ESR/tree/main/sw)
(`fpga_hello.S`, linker script, and a `build_fpga_hello.sh` helper). Replace it
with your own image to run application code on the board.
