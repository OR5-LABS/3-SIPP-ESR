#!/usr/bin/env bash
# formal/run_formal.sh — Run SymbiYosys BMC / Verilator formal elaboration check
set -euo pipefail
cd "$(dirname "$0")/.."

if command -v sby &>/dev/null; then
  echo "Running SymbiYosys bounded model check..."
  sby -f formal/three_sipp_esr.sby
else
  echo "sby not on PATH; running Verilator --lint-only formal SVA elaboration check..."
  C=rtl/common
  verilator --lint-only -Wall -DFORMAL -DRISCV_FORMAL \
    -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM -Wno-PINMISSING -Wno-TIMESCALEMOD -Wno-UNDRIVEN -Wno-PINCONNECTEMPTY -Wno-CASEINCOMPLETE -Wno-BLKSEQ \
    -I$C -Irtl \
    $C/three_sipp_es_pkg.sv \
    $C/three_sipp_es_alu.sv \
    $C/three_sipp_es_regfile.sv \
    $C/three_sipp_es_muldiv.sv \
    $C/three_sipp_es_csr.sv \
    $C/three_sipp_es_rvc.sv \
    $C/three_sipp_es_immgen.sv \
    $C/three_sipp_es_branch.sv \
    $C/three_sipp_es_decode.sv \
    $C/three_sipp_es_pmp.sv \
    rtl/three_sipp_es_core.sv \
    formal/three_sipp_esr_formal.sv --top-module three_sipp_esr_formal
  echo "FORMAL ELABORATION: PASS (install sby + z3 to execute full BMC depth=25)"
fi
