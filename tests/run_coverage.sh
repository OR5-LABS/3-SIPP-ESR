#!/usr/bin/env bash
# ==============================================================================
# tests/run_coverage.sh — Aggregated RTL Line Coverage for 3-SIPP-ESR (Verilator)
# ==============================================================================
set -euo pipefail
cd "$(dirname "$0")/.."

COVDIR="sim/cov"
mkdir -p "$COVDIR/dats"
rm -f "$COVDIR"/dats/*.dat

C="rtl/common"
R="rtl"

CELLS=(
  "$C/three_sipp_es_pkg.sv"
  "$C/three_sipp_es_alu.sv"
  "$C/three_sipp_es_regfile.sv"
  "$C/three_sipp_es_muldiv.sv"
  "$C/three_sipp_es_csr.sv"
  "$C/three_sipp_es_rvc.sv"
  "$C/three_sipp_es_immgen.sv"
  "$C/three_sipp_es_branch.sv"
  "$C/three_sipp_es_decode.sv"
  "$C/three_sipp_es_pmp.sv"
  "$R/three_sipp_es_core.sv"
  "$R/three_sipp_es_soc.sv"
  "$R/three_sipp_es_uart.sv"
  "$R/three_sipp_es_debug.sv"
)

VFLAGS="-Wno-fatal -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-TIMESCALEMOD -Wno-PINMISSING --binary --coverage-line -I$C -I$R -j 0"

echo "[COV-BUILD] Compiling coverage simulators..."
verilator $VFLAGS "${CELLS[@]}" tb/tb_three_sipp_es.sv \
  --top-module tb_three_sipp_es -Mdir "$COVDIR/obj_soc" -o "../tb_soc" > /dev/null

verilator $VFLAGS "${CELLS[@]}" tb/tb_three_sipp_es_priv.sv \
  --top-module tb_three_sipp_es_priv -Mdir "$COVDIR/obj_priv" -o "../tb_priv" > /dev/null

verilator $VFLAGS "${CELLS[@]}" tb/tb_three_sipp_es_debug.sv \
  --top-module tb_three_sipp_es_debug -Mdir "$COVDIR/obj_debug" -o "../tb_debug" > /dev/null

verilator $VFLAGS "$C/three_sipp_es_pkg.sv" "$R/three_sipp_es_axi_lite.sv" tb/tb_three_sipp_es_axi.sv \
  --top-module tb_three_sipp_es_axi -Mdir "$COVDIR/obj_axi" -o "../tb_axi" > /dev/null

verilator $VFLAGS "$C/three_sipp_es_pkg.sv" "$C/three_sipp_es_alu.sv" tb/tb_three_sipp_es_alu.sv \
  --top-module tb_three_sipp_es_alu -Mdir "$COVDIR/obj_alu" -o "../tb_alu" > /dev/null

verilator $VFLAGS "$C/three_sipp_es_pkg.sv" "$C/three_sipp_es_rvc.sv" tb/tb_three_sipp_es_rvc.sv \
  --top-module tb_three_sipp_es_rvc -Mdir "$COVDIR/obj_rvc" -o "../tb_rvc" > /dev/null

verilator $VFLAGS "$C/three_sipp_es_pkg.sv" "$C/three_sipp_es_decode.sv" tb/tb_three_sipp_es_decode.sv \
  --top-module tb_three_sipp_es_decode -Mdir "$COVDIR/obj_decode" -o "../tb_decode" > /dev/null

verilator $VFLAGS "$R/three_sipp_es_uart.sv" tb/tb_three_sipp_es_uart.sv \
  --top-module tb_three_sipp_es_uart -Mdir "$COVDIR/obj_uart" -o "../tb_uart" > /dev/null

verilator $VFLAGS "${CELLS[@]}" tb/tb_three_sipp_es_arch.sv \
  --top-module tb_three_sipp_es_arch -Mdir "$COVDIR/obj_arch" -o "../tb_arch" > /dev/null

# Compile software
TCP=$(command -v riscv-none-elf-gcc || command -v riscv32-unknown-elf-gcc || command -v riscv64-unknown-elf-gcc)
TCP_DIR=$(dirname "$TCP")
PREFIX=$(basename "$TCP" | sed 's/-gcc$//')
GCC="$TCP_DIR/$PREFIX-gcc"
OBJCOPY="$TCP_DIR/$PREFIX-objcopy"
PYTHON="$(command -v python3 || command -v python)"

mkdir -p programs/build
"$PYTHON" programs/build_smoke.py > /dev/null
"$PYTHON" programs/build_priv.py > /dev/null
"$PYTHON" programs/build_trig.py > /dev/null
"$PYTHON" programs/build_ntrap.py > /dev/null
"$PYTHON" programs/build_zcb.py > /dev/null

# Compile directed ASM
"$GCC" -march=rv32imac_zicsr -mabi=ilp32 -nostdlib -nostartfiles -Wl,-Ttext=0 \
  programs/three_sipp_esr_cov.S -o programs/build/three_sipp_esr_cov.elf
"$OBJCOPY" -O binary programs/build/three_sipp_esr_cov.elf programs/build/three_sipp_esr_cov.bin
python3 -c '
with open("programs/build/three_sipp_esr_cov.bin", "rb") as f:
    b = f.read()
pad = (4 - len(b) % 4) % 4
b += b"\x00" * pad
with open("programs/build/three_sipp_esr_cov.hex", "w") as out:
    for i in range(0, len(b), 4):
        w = int.from_bytes(b[i:i+4], "little")
        out.write(f"@{i//4:04x} {w:08x}\n")
'

echo "[COV-RUN] Running unit testbenches..."
./"$COVDIR"/tb_alu +verilator+coverage+file+"$COVDIR"/dats/alu.dat > /dev/null
./"$COVDIR"/tb_rvc +verilator+coverage+file+"$COVDIR"/dats/rvc.dat > /dev/null
./"$COVDIR"/tb_decode +verilator+coverage+file+"$COVDIR"/dats/decode.dat > /dev/null
./"$COVDIR"/tb_uart +verilator+coverage+file+"$COVDIR"/dats/uart.dat > /dev/null
./"$COVDIR"/tb_debug +verilator+coverage+file+"$COVDIR"/dats/debug.dat > /dev/null
./"$COVDIR"/tb_axi +verilator+coverage+file+"$COVDIR"/dats/axi.dat > /dev/null

echo "[COV-RUN] Running SoC programs..."
./"$COVDIR"/tb_soc +IMEM=programs/build/smoke.hex +MAXCYC=100000 +verilator+coverage+file+"$COVDIR"/dats/smoke.dat > /dev/null 2>&1 || true
./"$COVDIR"/tb_soc +IMEM=programs/build/zcb.hex   +MAXCYC=100000 +verilator+coverage+file+"$COVDIR"/dats/zcb.dat > /dev/null 2>&1 || true
./"$COVDIR"/tb_soc +IMEM=programs/build/three_sipp_esr_cov.hex +MAXCYC=100000 +verilator+coverage+file+"$COVDIR"/dats/cov.dat > /dev/null 2>&1 || true

echo "[COV-RUN] Running Privilege / Trigger / User-Trap test suites..."
for hex in programs/build/priv_*.hex programs/build/trig_*.hex programs/build/ntrap_*.hex; do
  [ -f "$hex" ] || continue
  tname=$(basename "$hex" .hex)
  ./"$COVDIR"/tb_priv +IMEM="$hex" +verilator+coverage+file+"$COVDIR/dats/${tname}.dat" > /dev/null 2>&1 || true
done

echo "[COV-RUN] Running Architectural compliance test suites..."
for hex in arch-test/build/*/*/*.hex; do
  [ -f "$hex" ] || continue
  tname=$(basename "$hex" .hex)
  ./"$COVDIR"/tb_arch +IMEM="$hex" +MAXCYC=100000 +verilator+coverage+file+"$COVDIR/dats/arch_${tname}.dat" > /dev/null 2>&1 || true
done

echo "[COV-REPORT] Generating annotated coverage report..."
rm -rf "$COVDIR/ann_all"
mkdir -p "$COVDIR/ann_all"
verilator_coverage --annotate "$COVDIR/ann_all" --annotate-min 1 --annotate-all "$COVDIR"/dats/*.dat > /dev/null

python3 - << 'PY'
import os, glob, re

files = glob.glob("sim/cov/ann_all/*")
mod_stats = {}
core_hit = 0
core_total = 0

cov_re = re.compile(r"^(\s*\d+|%[0-9a-fA-F]+)\s")

for f in sorted(files):
    bn = os.path.basename(f)
    if not (bn.endswith(".sv") or bn.endswith(".v")): continue
    if bn.startswith("tb_") or "assert" in bn or "ram" in bn: continue
    hit = 0
    total = 0
    with open(f, "r", errors="ignore") as fp:
        for line in fp:
            if "verilator_coverage:" in line: continue
            m = cov_re.match(line)
            if m:
                token = m.group(1).strip()
                total += 1
                if not token.startswith("%"):
                    hit += 1
    if total > 0:
        mod_stats[bn] = (hit, total, (hit/total)*100)
        core_hit += hit
        core_total += total

print(f"\n=================================================================")
print(f"       3-SIPP-ESR AGGREGATE RTL LINE COVERAGE: {core_hit/core_total*100:.2f}% ({core_hit}/{core_total})")
print(f"=================================================================\n")
for m, (h, t, p) in sorted(mod_stats.items(), key=lambda x: x[1][2], reverse=True):
    print(f"{m:32s}: {h:4d} / {t:4d} ({p:6.2f}%)")
print("-" * 55)
PY
