# Debug

3-SIPP-ESR implements **RISC-V External Debug**: a JTAG Transport Module (DTM)
plus a Debug Module (DM) that let an external debugger halt the core and inspect
or modify its state. Hardware triggers add self-hosted breakpoints and
watchpoints.

## Debug Module

- **Halt / resume** — request a halt at an instruction boundary; the core enters
  debug mode, saves the PC to `dpc`, sets `dcsr.cause`, and parks. `resume`
  restores `dpc` and continues.
- **Single-step** — execute one instruction and re-enter debug.
- **Register access** — read and write any GPR (and CSRs) through the abstract
  command interface while halted.
- **`ebreak`** — with `dcsr.ebreakm` set, `ebreak` enters debug mode
  instead of trapping, in Machine and in User mode. `dcsr.prv` reads Machine.

The DTM/DM (`rtl/three_sipp_esr_debug.sv`) follows the 0.13 debug specification
with
32-bit abstract register access and 32-bit system bus access, single and in blocks; in the reference SoC the system bus
reaches IMEM and DRAM. It is tested in simulation with a bit-banged JTAG testbench.
`build.sh debug` halts the core, reads and writes GPRs and memory, single-steps,
resumes, and checks that a halt during a divide loses nothing.

## Hardware triggers

The default and `SECURE` builds have two `mcontrol6` triggers with equal match:

- **Execute (PC-match) breakpoint** — compares the PC with `tdata2`.
- **Load/store (address-match) watchpoint** — compares the address of a data access with `tdata2`.

A trigger is enabled by its `m` bit and then matches in Machine and in User mode.
If the same instruction also causes another exception, a trigger with `action` = 0 leaves the
cause of that exception in place.

A trigger can raise a breakpoint exception (cause 3, `mtval` = the matched PC or
address) or enter debug mode. Triggers are programmed through `tselect` /
`tdata1` / `tdata2` and enumerated via `tinfo`. `build.sh trig` and
`build.sh priv` cover the breakpoint exception, `build.sh trigger` covers Debug
Mode entry over JTAG, all with near-miss negative controls.
