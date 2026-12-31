# Bus Integration

3-SIPP-ESR presents a simple native memory interface out of the core, and ships a
standalone **AXI4-Lite** master bridge.

## Native interface

The core has an instruction port and a load/store port with byte strobes. Both
are synchronous-read: the address is valid in one cycle, the data must be
returned in the next. Everything on these ports
answers in exactly one cycle. The instruction port also has a read
enable, `imem_en`; while it is 0 the memory must keep `imem_rdata` unchanged. The reference SoC
(`three_sipp_esr_soc.sv`) wires them to on-chip memories and peripherals.

## AXI4-Lite bridge

`rtl/three_sipp_esr_axi_lite.sv` is an **AXI4-Lite master** that adapts a
valid/ready request interface to the five AXI channels (AW / W / B / AR / R) with
`VALID`/`READY` handshakes and byte strobes (`WSTRB`). It carries one
outstanding transaction and returns the AXI response (`OKAY` / `SLVERR`) with
each result.

The bridge is a separate block for a requester that waits for `req_ready` and
`rsp_valid`; the native ports of the core use the fixed one-cycle response described above.

### Verification

`build.sh axi` exercises the bridge against a WSTRB-aware slave-memory BFM that
injects wait states, checking:

- word and sub-word (byte / half, via `WSTRB`) read/write integrity;
- untouched-cell preservation;
- error handling — a poisoned address returns `SLVERR` on both read and write,
  with a load-bearing negative control (expecting `OKAY` there fails).

Expected output:

```
AXI: PASS
```
