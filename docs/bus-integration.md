# Bus Integration

3-SIPP-ESR presents a simple native memory interface out of the core, and ships a
standalone **AXI4-Lite** master bridge.

## Native interface

The core has an instruction port and a load/store port with byte strobes. Both
are synchronous-read: the address is valid in one cycle, the data must be
returned in the next. **There is no ready or wait signal**, so everything on
these ports must answer in exactly one cycle. The instruction port also has a read
enable, `imem_en`; while it is 0 the memory must keep `imem_rdata` unchanged. The reference SoC
(`three_sipp_esr_soc.sv`) wires them to on-chip memories and peripherals.

## AXI4-Lite bridge

`rtl/three_sipp_esr_axi_lite.sv` is an **AXI4-Lite master** that adapts a
valid/ready request interface to the five AXI channels (AW / W / B / AR / R) with
`VALID`/`READY` handshakes and byte strobes (`WSTRB`). It carries one
outstanding transaction and propagates the AXI response (`OKAY` / `SLVERR`) back
to the core.

> **Limitation:** the bridge is not connected to the core and cannot be connected
> directly: an AXI transfer takes a variable number of cycles, and the core has no
> input to make it wait. It is verified on its own against a bus model.

### Verification

`build.sh axi` exercises the bridge against a WSTRB-aware slave-memory BFM that
injects wait states on every channel, checking:

- word and sub-word (byte / half, via `WSTRB`) read/write integrity;
- untouched-cell preservation;
- error handling — a poisoned address returns `SLVERR` on both read and write,
  with a load-bearing negative control (expecting `OKAY` there fails).

Expected output:

```
AXI: PASS
```

