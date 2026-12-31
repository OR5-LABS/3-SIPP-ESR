# Instruction Set

3-SIPP-ESR implements **RV32IMAC** plus the `B` bit-manipulation and `Zcb`
code-size extensions.

## Base and standard extensions

| Extension | Description |
|-----------|-------------|
| **RV32I** | base 32-bit integer instruction set |
| **M** | integer multiply / divide (`MUL`, `MULH*`, `DIV*`, `REM*`) |
| **A** | atomics — `LR.W` / `SC.W` and the nine `AMO<op>.W` operations |
| **C** | compressed 16-bit instructions |
| **Zicsr** | control-and-status register access |
| **Counters** | `cycle` and `instret`, with their high halves |
| **Zifencei** | `FENCE.I` |

## Bit-manipulation (`B`)

The ratified `B` set (`Zba`, `Zbb`, `Zbs`) is supported, plus `Zbc` and `Zicond`:

| Sub-extension | Instructions |
|---------------|--------------|
| **Zba** | address generation — `SH1ADD`, `SH2ADD`, `SH3ADD` |
| **Zbb** | basic bit-manip — `ANDN`, `ORN`, `XNOR`, `CLZ`, `CTZ`, `CPOP`, `MIN[U]`, `MAX[U]`, `SEXT.B/H`, `ZEXT.H`, `ROL`, `ROR[I]`, `ORC.B`, `REV8` |
| **Zbc** | carry-less multiply — `CLMUL`, `CLMULH`, `CLMULR` |
| **Zbs** | single-bit — `BCLR`, `BEXT`, `BINV`, `BSET` (+ immediates) |
| **Zicond** | conditional zero — `CZERO.EQZ`, `CZERO.NEZ` |

## Code size (`Zcb`)

The `Zcb` compressed encodings shrink common sequences: compressed sub-word
loads/stores (`c.lbu`, `c.lhu`, `c.lh`, `c.sb`, `c.sh`), and compressed
`c.zext.*` / `c.sext.*` / `c.not` / `c.mul`. `c.sext.b`, `c.sext.h` and `c.zext.h` belong
to the bit-manipulation option (`ZB`).

## Atomics (`A`)

`LR.W` sets a word reservation; `SC.W` succeeds only if the reservation is
still valid (any store or atomic in between ends it); the nine `AMO<op>.W` variants
(`swap`, `add`, `and`, `or`, `xor`, `min`, `max`, `minu`, `maxu`) perform a
read-modify-write to a naturally-aligned word.

## Misaligned access

Misaligned loads and stores are handled **in hardware** rather than trapping; one that
crosses a word boundary takes a second memory beat. Misaligned atomics trap.

## Privileged ISA

Machine mode is always present. The `SECURE` configuration adds User mode. User-level
traps (`N` draft) are a separate option, `USER_TRAPS`, off by default. See
[Privilege & Security](privilege-and-security.md) and [CSRs](csrs.md).

## Conformance

The smoke program is compared retire by retire with a golden RV32IM ISA model;
results of the RISC-V Architectural Certification Tests are recorded in `tests.md`
— see [Verification](verification.md).
