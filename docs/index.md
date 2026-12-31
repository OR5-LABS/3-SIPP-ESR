# 3-SIPP-ESR

**3-SIPP-ESR** is a **3-stage pipelined RV32IMAC** processor core. It has an
in-order fetch / execute / memory-writeback pipeline with result forwarding,
synchronous-read memory ports and a dynamic branch predictor.

It is meant for microcontrollers, controllers, peripherals and FPGA soft cores.

## What you get

- **RV32IMAC** base, plus the **`B`** bit-manipulation set (`Zba`/`Zbb`/`Zbc`/`Zbs`)
  and **`Zcb`** code-size instructions, with `Zicsr`,
  `Zifencei` and `Zicond`.
- A **3-stage in-order pipeline**: a load, atomic, multiply, `MIN`/`MAX`, bit count
  or carry-less multiply costs one extra cycle only when the next instruction uses its
  result.
- A **dynamic branch predictor** — gshare direction predictor + BTB + return
  address stack.
- Optional **M/U privilege** and an **8-region PMP** (with Smepmp)
  in the `SECURE` configuration, and hardware **debug triggers** in the default and
  `SECURE` configurations.
- Hardware **misaligned** load/store support.
- **RISC-V External Debug** (JTAG DTM + Debug Module), tested in simulation.
- A standalone **AXI4-Lite** master bridge.
- A **FreeRTOS** port, tested in simulation.
- A **verification** flow: self-checking tests, golden-model
  co-simulation, RVFI, and a Debug-Module self-check. Architecture tests, random tests and
  formal checks are recorded in [tests.md](https://github.com/OR5-LABS/3-SIPP-ESR/blob/main/tests.md).

## Where to start

- New here? Read [Getting Started](getting-started.md) to build and run the
  self-checking tests.
- Want the microarchitecture? See [Architecture](architecture.md) and
  [Branch Prediction](branch-prediction.md).
- Integrating it into an SoC? See [Memory Map](memory-map.md),
  [Bus Integration](bus-integration.md), and [Debug](debug.md).

## License

3-SIPP-ESR is released under the [MIT License](https://opensource.org/licenses/MIT).
