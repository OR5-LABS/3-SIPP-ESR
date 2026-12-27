#!/usr/bin/env bash
# irq_once.sh [work dir]: runs irq_once.sv for the three configurations (proof by induction), shows that the cases
# can happen (cover), and checks that the proof fails when the trap leaves mstatus.MIE set. Needs yosys with
# read_slang, sby and boolector on PATH.
set -uo pipefail
H=$(cd "$(dirname "$0")" && pwd); W=$(mkdir -p "${1:-/tmp/irq_once}" && realpath "${1:-/tmp/irq_once}")
p(){ # name, mode, depth, defines, RTL
  local C=$5/common; printf '[options]\nmode %s\ndepth %s\n[engines]\nsmtbmc boolector\n[script]\nread_slang --single-unit --allow-use-before-declare --top irq_once -D SYNTHESIS %s -I %s -I %s %s\nprep -flatten -top irq_once\n' \
    $2 $3 "$4" "$C" "$5" "$C/three_sipp_esr_pkg.sv $(ls $C/*.sv | grep -v _pkg | tr '\n' ' ') $5/three_sipp_esr_compact.svh $5/three_sipp_esr_core.sv $H/irq_once.sv" > "$W/$1.sby"
  (cd "$W"; sby -f $1.sby > $1.log 2>&1); echo "$1: $(grep -oE 'DONE \([A-Z]+' "$W/$1.log" | cut -c7-) $(grep -ohE 'successful proof by k-induction|failed assertion [a-zA-Z_.]+|reached cover statement [a-zA-Z_.]+' "$W/$1.log" | sort -u | paste -sd,)"; }
R=$(realpath "$H/../../rtl")
p default prove 6 "" "$R"; p secure prove 6 "-D SECURE_CFG" "$R"; p compact prove 6 "-D COMPACT_CFG" "$R"; p secure_cover cover 18 "-D SECURE_CFG" "$R"
cp -r "$R" "$W/bug"; python3 - "$W/bug/common/three_sipp_esr_csr.sv" <<'P'
import sys
s=open(sys.argv[1]).read(); a="mstatus[MIE_BIT]  <= 1'b0;"; assert s.count(a)==1; open(sys.argv[1],'w').write(s.replace(a,"mstatus[MIE_BIT]  <= 1'b1;"))
P
p planted_bug bmc 16 "-D SECURE_CFG" "$W/bug"
