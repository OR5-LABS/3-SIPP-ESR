# Traps & Interrupts

3-SIPP-ESR implements **precise** traps: when an instruction faults, no later
instruction has changed architectural state, and the trapping instruction's PC
is recorded in `mepc` (or `uepc` for a delegated user trap).

## Synchronous exceptions

| Cause | Condition |
|-------|-----------|
| 1 | instruction access fault (PMP) |
| 2 | illegal instruction, including reserved codes such as `ECALL` with a register field that is not zero |
| 3 | breakpoint (`EBREAK`, or a hardware trigger) |
| 4 | misaligned `LR.W` |
| 5 | load access fault (PMP) |
| 6 | misaligned `SC.W` or `AMO` |
| 7 | store/AMO access fault (PMP) |
| 8 | environment call from User mode (`SECURE`) |
| 11 | environment call from Machine mode |

Access faults come from the PMP.

## Interrupts

The core accepts the standard machine interrupt lines, gated by `mie` and, in
Machine mode, by `mstatus.MIE`; in User mode they are always enabled. Priority:
external, software, timer:

- **Machine timer** (`MTIP`) — driven by the CLINT `mtime` / `mtimecmp`.
- **Machine software** (`MSIP`) — the CLINT software-interrupt register.
- **Machine external** (`MEIP`) — from a platform interrupt source.

An interrupt is taken in front of the next instruction, whatever that is: the instruction is
dropped and `mepc` points at it. An interrupt that is pending when a CSR write or `mret` enables it is
taken before the following instruction. A divide or multi-beat access in progress finishes first.
While single-stepping, interrupts are off; a halt request that meets a pending interrupt stops
the hart at the handler.

On an accepted trap the core saves the PC to `mepc`, records the cause in
`mcause` (and the faulting value in `mtval`), updates `mstatus`, and vectors to
`mtvec`. `MRET` restores the pre-trap state and resumes.

## Delegation to User mode (`N`)

With `SECURE=1` and `USER_TRAPS=1` (off by default; the `N` draft), selected exceptions can be
delegated to User mode via `medeleg`. A delegated trap vectors to `utvec`, saves
`uepc` / `ucause` / `utval`, keeps the core in User mode, and returns with
`URET`. This lets a user-level runtime handle its own traps without entering
Machine mode.
