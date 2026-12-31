# Architecture

3-SIPP-ESR is a **3-stage, in-order, single-issue** pipeline. One instruction is
fetched, executed, and retired per cycle in the common case; variable-latency
operations (divide, misaligned access, atomics) extend transparently
through a small set of stall conditions.

## Pipeline
![3-SIPP-ESR Block Diagram](architecture.svg)

- **F — fetch + predict.** The word requested in the previous cycle arrives, is
  aligned and (if compressed) expanded. The next fetch address is formed from
  registers (PC, BTB, direction counters, return stack) plus two "is it
  compressed" checks, so a predicted-taken branch costs no bubble.
- **X — decode, operand fetch, execute.** Decodes, reads the register file,
  forwards, and executes ALU / bit-manipulation / branch / CSR operations.
  Traps and interrupts are decided here. The load/store address, store data and
  write enables are driven in this stage.
- **W — memory data, writeback.** Load data arrives and is aligned, the partial
  products of a multiply are summed, `MIN`/`MAX`, bit counting and carry-less
  multiply are evaluated, and the result is written to the register file. The second beat of a misaligned access and the write of an atomic are
  issued from here.

## Memory interface

Both ports are **synchronous-read**: an address presented in one cycle returns
data in the next, as block RAM and SRAM macros do. Every access is
answered in exactly one cycle. The instruction port has a read enable, `imem_en`: while
it is 0 the memory must hold its last output.

## Hazard handling

- **Forwarding:** ALU, CSR and link results are bypassed from W to X, so
  dependent instructions run back to back.
- **Use stall:** a load, atomic, multiply, `MIN`/`MAX`, bit count or carry-less
  multiply whose result is used by the very next
  instruction stalls X for one cycle (`LOAD_STALL=1`, the default). With
  `LOAD_STALL=0` the value is forwarded in the same cycle instead, at the price
  of a memory-to-ALU path within one clock.
- **Multi-cycle operations:** divides (3 to 20 cycles with the default divider), the second beat of a
  misaligned access (1 cycle) and atomic read-modify-writes (2 cycles) hold the
  pipeline. In `SECURE` builds an access or instruction that spans two words
  takes one more cycle for its second PMP lookup.
- **CSR accesses:** a CSR write takes effect one cycle after the instruction leaves
  X, and the next instruction waits for it. A CSR instruction also waits one cycle
  after another instruction, so that `minstret` is exact.
- **Redirect:** mispredictions, traps, interrupts, `mret` and `fence.i` are applied from a
  register and cost two bubbles.

## Datapath leaf cells

The reusable datapath blocks live in [`rtl/common/`](https://github.com/OR5-LABS/3-SIPP-ESR/tree/main/rtl/common):
the ALU, the late bit-manipulation unit, the divide unit, the
register file, the CSR file, the immediate generator, the branch comparator,
the instruction decoder, the RVC (compressed) expander, and the PMP checker.
The core, SoC, UART, AXI4-Lite bridge, and Debug Module live in `rtl/`.

See [Branch Prediction](branch-prediction.md) for the predictor, and
[Instruction Set](isa.md) for the supported ISA.
