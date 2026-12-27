#!/usr/bin/env bash
# pmp_access.sh <work dir> [rtl dir] [cover] : unbounded proof (k-induction) of pmp_access.sv, SECURE=1 with
# N entries (default 8). "cover" instead shows that each kind of fault can really happen.
# Needs yosys with the slang frontend, yosys-smtbmc and an SMT solver (SOLVER, default yices).
set -uo pipefail
W=$1; H=$(cd "$(dirname "$0")" && pwd); R=${2:-$H/../../rtl}; M=${3:-prove}; N=${N:-8}; K=${K:-3}; S=${SOLVER:-yices}; rm -rf $W; mkdir -p $W; cp -r $R $W/rtl
python3 - $W/rtl/three_sipp_esr_core.sv $H/pmp_access.sv <<'PY'
import sys
s=open(sys.argv[1]).read(); i=s.rindex("endmodule"); open(sys.argv[1],"w").write(s[:i]+open(sys.argv[2]).read()+s[i:])
PY
D=""; [ $M = cover ] && D="-D FV_COVER"
yosys -q -l $W/yosys.log -p "read_slang --single-unit --allow-use-before-declare --top three_sipp_es_core -D SYNTHESIS $D -G SECURE=1 -G NPMP=$N -G BTB_BITS=2 -G BHT_BITS=5 -I $W/rtl/common -I $W/rtl $W/rtl/common/three_sipp_esr_pkg.sv $(ls $W/rtl/common/*.sv | grep -v -e _pkg -e _ecc | tr '\n' ' ') $W/rtl/three_sipp_esr_core.sv; prep -flatten -top three_sipp_es_core; chformal -lower; memory_map -formal; opt -full; async2sync; dffunmap; opt_clean; write_smt2 -wires $W/m.smt2" > /dev/null 2>&1 || { echo "ELABORATION FAILED"; grep -m5 -i error $W/yosys.log; exit 1; }
if [ $M = cover ]; then yosys-smtbmc --noprogress -s $S -c -t 16 $W/m.smt2 > $W/cover.txt 2>&1; grep -E 'Reached|Unreached|Status' $W/cover.txt; exit; fi
yosys-smtbmc --noprogress -s $S -t $((K+1)) --dump-vcd $W/base.vcd $W/m.smt2 > $W/base.txt 2>&1; b=$(grep -oE 'Status: \w+' $W/base.txt | tail -1)
yosys-smtbmc --noprogress -s $S -i -t $K --dump-vcd $W/ind.vcd $W/m.smt2 > $W/ind.txt 2>&1; i=$(grep -oE 'Status: \w+' $W/ind.txt | tail -1)
grep -h 'Assert failed' $W/base.txt $W/ind.txt | head -4
[ "$b $i" = "Status: PASSED Status: PASSED" ] && { echo "PMP access, $N entries: PROVED (k=$K)"; exit 0; }; echo "PMP access, $N entries: NOT PROVED (base ${b#Status: }, induction ${i#Status: }, k=$K)"; exit 1
