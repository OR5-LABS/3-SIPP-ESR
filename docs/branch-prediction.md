# Branch Prediction

3-SIPP-ESR has a **dynamic branch predictor** in the fetch stage. Because branch
resolution otherwise costs a pipeline bubble on every taken branch, prediction
is the single largest contributor to the core's throughput.

## Components

- **BTB — Branch Target Buffer.** A direct-mapped table that remembers the
  targets of previously-taken branches and jumps and marks returns, so the target
  is known in the fetch stage. The index is **halfword-granular** (it includes `pc[1]`)
  so compressed (16-bit) instructions do not alias in the BTB.
- **gshare direction predictor.** A table of 2-bit saturating counters indexed
  by the fetch PC XOR-ed with a global branch-history register, predicting
  taken / not-taken for conditional branches.
- **RAS — Return Address Stack.** A small stack pushed on calls
  (`jal`/`jalr` writing `x1`/`x5`) and popped on returns, so function returns
  are predicted. A return occupies a BTB entry that marks it as a return; its
  target comes from the stack.

## Operation

On each fetch, the predictor produces a next-PC. A predicted-taken branch
redirects the front end in the same cycle. When the branch actually resolves in
the execute stage:

- a **correct** prediction costs nothing — the pipeline flows;
- a **misprediction** flushes the wrongly-fetched instructions, redirects the
  front end to the correct PC (two bubbles), and updates the predictor tables
  and global history.

Prediction is a pure performance optimisation: mispredicts are always corrected,
so architectural results are identical with or without the predictor.

## Verification

The predictor is exercised by the smoke workload and is covered by
the golden-model co-simulation and the RVFI self-check. `build.sh directed`
includes a program that replaces a predicted jump by an ordinary instruction
(`btb_stale`). See [Verification](verification.md).
