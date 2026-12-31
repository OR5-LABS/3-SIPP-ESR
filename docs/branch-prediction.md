# Branch Prediction

3-SIPP-ESR has a **dynamic branch predictor** in the fetch stage. Without
prediction every taken branch or jump costs two bubbles; a correct prediction costs none.

## Components

- **BTB — Branch Target Buffer.** A direct-mapped table of 128 entries that remembers the
  targets of previously-taken branches and jumps and marks returns, so the target
  is known in the fetch stage. The index is **halfword-granular** (it includes `pc[1]`),
  so two compressed (16-bit) instructions in one word get different entries. The tags are
  partial: a false hit is possible and costs a misprediction, not a wrong result.
- **gshare direction predictor.** A table of 256 2-bit saturating counters indexed
  by the fetch PC XOR-ed with a 4-bit global branch-history register, predicting
  taken / not-taken for conditional branches.
- **RAS — Return Address Stack.** A stack of 8 entries pushed on calls
  (`jal`/`jalr` writing `x1`/`x5`) and popped on returns, so function returns
  are predicted. A return occupies a BTB entry that marks it as a return; its
  target comes from the stack.

## Operation

On each fetch, the predictor produces a next-PC. A predicted-taken branch
redirects the front end in the same cycle. When the branch actually resolves in
the execute stage:

- a **correct** prediction costs nothing — the pipeline flows;
- a **misprediction** flushes the wrongly-fetched instructions, redirects the
  front end to the correct PC (two bubbles).

Every branch and jump updates the predictor when it resolves: the counters and the global
history on conditional branches, the BTB when the branch or jump is taken.

Prediction affects only speed: the execute stage checks every prediction and corrects
wrong ones.

## Verification

The predictor is exercised by the smoke workload and is covered by
the golden-model co-simulation and the RVFI self-check. `build.sh directed`
includes a program that replaces a predicted jump by an ordinary instruction
(`btb_stale`). See [Verification](verification.md).
