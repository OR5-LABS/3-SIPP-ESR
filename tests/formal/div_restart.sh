#!/usr/bin/env bash
# div_restart.sh <work dir> [rtl dir] : unbounded proof (k-induction, all inputs free) of div_restart.sv
# for each configuration. Needs yosys with the slang frontend, yosys-smtbmc and yices on PATH.
set -uo pipefail
W=$1; H=$(cd "$(dirname "$0")" && pwd); R=${2:-$H/../../rtl}; K=${K:-6}; mkdir -p $W; bad=0
one() { n=$1; def=$2; want=$3; shift 3; d=$W/$n; rm -rf $d; mkdir -p $d; cp -r $R $d/rtl
  python3 - $d/rtl/three_sipp_esr_core.sv $H/div_restart.sv <<'PY'
import sys
s=open(sys.argv[1]).read(); i=s.rindex("endmodule"); open(sys.argv[1],"w").write(s[:i]+open(sys.argv[2]).read()+s[i:])
PY
  g=""; for p in "$@"; do g="$g -G $p"; done
  yosys -q -l $d/yosys.log -p "read_slang --single-unit --allow-use-before-declare --top three_sipp_es_core -D SYNTHESIS $def $g -I $d/rtl/common -I $d/rtl $d/rtl/common/three_sipp_esr_pkg.sv $(ls $d/rtl/common/*.sv | grep -v -e _pkg -e _ecc | tr '\n' ' ') $d/rtl/three_sipp_esr_core.sv; prep -flatten -top three_sipp_es_core; chformal -lower; memory_map -formal; opt -full; async2sync; dffunmap; opt_clean; write_smt2 -wires $d/m.smt2" > /dev/null 2>&1 || { echo "$n: ELABORATION FAILED"; grep -m3 -i error $d/yosys.log; bad=1; return; }
  yosys-smtbmc -s yices -t ${B:-$((K+2))} --dump-vcd $d/base.vcd $d/m.smt2 > $d/base.txt 2>&1; b=$(grep -oE 'Status: \w+' $d/base.txt | tail -1)
  yosys-smtbmc -s yices -i -t $K --dump-vcd $d/ind.vcd $d/m.smt2 > $d/ind.txt 2>&1; i=$(grep -oE 'Status: \w+' $d/ind.txt | tail -1)
  r=FAIL; [ "$b $i" = "Status: PASSED Status: PASSED" ] && r=PROVED; echo "$n: $r (base ${b#Status: }, induction ${i#Status: }, k=$K; expected $want)"; [ $r = $want ] || bad=1; }
C="SECURE=1 ZB=0 DEBUG=0 TRIGGERS=0 HPM=0 NPMP=0 SMALL=1 BTB_TGTW=19"
S="BTB_BITS=2 BHT_BITS=5"                      # small predictor tables: they only hold guesses
one default      "-D FV_NOKEEP" PROVED SECURE=0 $S
one default_ls0  "-D FV_NOKEEP" PROVED SECURE=0 LOAD_STALL=0 $S
one compact      "-D FV_NOKEEP" PROVED $C $S
one compact_ls0  "-D FV_NOKEEP" PROVED $C LOAD_STALL=0 $S
one compact_slow "-D FV_NOKEEP" PROVED $C FAST_DIV=0 $S
one secure       "" PROVED SECURE=1 $S
one secure_ls0   "" PROVED SECURE=1 LOAD_STALL=0 $S
one compact_pmp4 "" PROVED $C NPMP=4 $S
# control: with PMP a result really has to wait (md_have is reached from reset)
B=14 one secure_keep "-D FV_NOKEEP" FAIL SECURE=1 $S
exit $bad
