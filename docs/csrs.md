# Control & Status Registers

3-SIPP-ESR implements the machine-mode CSRs required for trap handling, timers,
and identification, plus the protection CSRs in the
`SECURE` configuration.

## Machine-mode CSRs

| CSR | Purpose |
|-----|---------|
| `misa` | ISA identification (RV32 + I/M/A/C + B; U when `SECURE`) |
| `mstatus` | global interrupt-enable, previous privilege (`MPP`), `MPRV`, `TW` (the last two with `SECURE`) |
| `mtvec` | machine trap-vector base (direct mode; the mode bits read 0) |
| `mepc` | machine exception PC |
| `mcause` | machine trap cause |
| `mtval` | machine trap value (faulting address or instruction; 0 for an illegal compressed instruction) |
| `mie` / `mip` | interrupt-enable / interrupt-pending |
| `mscratch` | scratch register for trap handlers |
| `mcycle` / `minstret` | cycle and retired-instruction counters (writable) |
| `cycle` / `instret` | read-only views of the two; illegal in User mode (`mcounteren` reads 0) |
| `mhpmcounter3..6` / `mhpmevent3..6` | event counters: cycles, instructions, branches, taken branches, loads, stores |
| `mvendorid` / `marchid` / `mhartid` | identification |

## User-trap (`N`) CSRs — `SECURE` with `USER_TRAPS=1`

Off by default. When the `N` draft is enabled with `USER_TRAPS=1`, the corresponding user-level trap
CSRs are provided: `ustatus`, `uie`, `uip`, `utvec`, `uepc`, `ucause`, `utval`,
`uscratch`, together with `medeleg` for delegating exceptions to User mode and
the `URET` instruction. Interrupts are taken in Machine mode; `uie` and
`uip` are plain read/write registers. See
[Privilege & Security](privilege-and-security.md).

## Protection CSRs — `SECURE`

The 8-region PMP is configured through `pmpcfg0..1` and `pmpaddr0..7`, with `mseccfg` for the Smepmp (enhanced PMP) rules.

## Debug-trigger CSRs

The two hardware triggers are present with `TRIGGERS=1` (default and `SECURE`) and use `tselect`, `tdata1` (`mcontrol6`), `tdata2`, and `tinfo`.
See [Debug](debug.md).

## Access rules

An access to a machine-mode CSR from User mode, or a write to a read-only CSR,
raises an illegal-instruction exception. So does any access to a CSR that
does not exist. These CSRs are present and read 0:
`mstatush`, `mimpid`, `mconfigptr`, `mhpmcounter7..31`, `mhpmevent7..31`; with
`SECURE` also `mcounteren`, `menvcfg`, `menvcfgh` and, with PMP, `mseccfgh`, `pmpcfg2..3` and
`pmpaddr8..15`.
