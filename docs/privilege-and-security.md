# Privilege & Security

3-SIPP-ESR runs in **Machine mode** by default. The **`SECURE`** configuration
adds User mode and physical memory protection.

## Privilege modes (`SECURE`)

- **Machine (M)** — full access; the reset mode and trap-handling mode.
- **User (U)** — reduced privilege for application code; M-only CSR access and
  privileged instructions trap to Machine mode.
- **User-level traps (`USER_TRAPS=1`, off by default)** — from the `N`
  draft: selected exceptions can be *delegated* to User mode via
  `medeleg`, handled through the user trap CSRs (`utvec`/`uepc`/`ucause`/…) and
  returned with `URET`, all without leaving User mode.

`mret` drops to the privilege recorded in `mstatus.MPP`; a U-mode `ecall`
returns to Machine mode with cause 8. `WFI` in User mode is illegal when
`mstatus.TW` is set.

## Physical Memory Protection (PMP)

The `SECURE` core includes an **8-region PMP**:

- **Matching:** TOR (top-of-range), NA4, and NAPOT.
- **Permissions:** read / write / execute, checked on instruction fetch and on
  load/store *after* address generation. An access or instruction that spans two
  words is checked for both.
- **Locking:** locked entries apply to Machine mode too; a locked TOR entry also
  locks the address register below it.
- **Smepmp (`mseccfg`):** enhanced-PMP semantics: machine mode lockdown (`MML`,
  enforced with the Smepmp 1.0 permission table and its `pmpcfg` write rules),
  Machine-mode whitelisting (`MMWP`) and rule-lock bypass (`RLB`, which cannot
  be set while a rule is locked).

A U-mode access that violates a PMP region raises a precise access fault
(instruction = cause 1, load = cause 5, store/AMO = cause 7) with the faulting
address in `mtval`; the Machine handler can inspect and recover.

## What the tests show

The `build.sh priv` target runs 24 directed programs, most of them in pairs with a
negative control. Among other things they check:

- entering User mode and returning via `ecall` (correct cause);
- a U-mode M-CSR access trapping as illegal;
- a PMP store violation and an instruction-fetch violation faulting precisely,
  then recovering;
- a delegated user trap vectoring to `utvec` and returning with `URET` (the test
  bench sets `USER_TRAPS=1`).

See [Debug](debug.md) for the hardware trigger (breakpoint/watchpoint) support.
