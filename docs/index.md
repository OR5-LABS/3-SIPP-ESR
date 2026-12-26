# 3-SIPP-ESR

**3-SIPP-ESR** is a compact, high-performance **3-stage pipelined RV32IMAC**
processor core. It runs a classic in-order fetch / execute / memory-writeback
pipeline with result forwarding, synchronous-read memory ports and a
dynamic branch predictor — giving strong per-clock throughput in a small,
readable design.

It is built for embedded and control-plane roles that want more performance
than a minimal multi-cycle core without the area of an application processor:
microcontrollers, real-time controllers, smart peripherals, and FPGA soft
cores.

## What you get

- **RV32IMAC** base, plus the **`B`** bit-manipulation set (`Zba`/`Zbb`/`Zbc`/`Zbs`)
  and **`Zcb`** code-size instructions, with `Zicsr`.
- A **3-stage in-order pipeline**: a load, atomic or multiply costs one extra cycle
  only when the next instruction uses its result.
- A **dynamic branch predictor** — gshare direction predictor + BTB + return
  address stack.
- Optional **M/U privilege** with user-trap delegation and an **8-region PMP** (with Smepmp)
  in the `SECURE` configuration, and hardware **debug triggers** in both builds.
- Hardware **misaligned** load/store support.
- **RISC-V External Debug** (JTAG DTM + Debug Module).
- A standalone **AXI4-Lite** master bridge (not connected to the core).
- A ready-to-run **FreeRTOS** port.
- A **verification** flow: self-checking tests, golden-model
  co-simulation, RVFI, and a Debug-Module self-check.

## Where to start

- New here? Read [Getting Started](getting-started.md) to build and run the
  self-checking tests.
- Want the microarchitecture? See [Architecture](architecture.md) and
  [Branch Prediction](branch-prediction.md).
- Integrating it into an SoC? See [Memory Map](memory-map.md),
  [Bus Integration](bus-integration.md), and [Debug](debug.md).

## License

3-SIPP-ESR is released under the [MIT License](https://opensource.org/licenses/MIT).
