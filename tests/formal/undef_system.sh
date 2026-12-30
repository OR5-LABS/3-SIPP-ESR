#!/usr/bin/env bash
# undef_system.sh <work dir> [rtl dir] : unbounded proof (k-induction, all inputs free) of undef_system.sv for the
# three configurations, a cover run, and two planted faults that must be found. Needs yosys with the slang
# frontend, yosys-smtbmc and an SMT solver (SOLVER, default yices) on PATH.
set -uo pipefail
W=$1; H=$(cd "$(dirname "$0")" && pwd); R=${2:-$H/../../rtl}; S=${SOLVER:-yices}; K=2; mkdir -p $W; bad=0
one() { n=$1; want=$2; def=$3; old=$4; new=$5; shift 5; d=$W/$n; rm -rf $d; mkdir -p $d; cp -r $R $d/rtl
  python3 - $d/rtl/three_sipp_esr_core.sv $H/undef_system.sv "$old" "$new" <<'PY' || { echo "$n: NOT PREPARED"; bad=1; return; }
import sys
s=open(sys.argv[1]).read(); o,n=sys.argv[3:5]
if o: assert s.count(o)==1; s=s.replace(o,n)
i=s.rindex("endmodule"); open(sys.argv[1],"w").write(s[:i]+open(sys.argv[2]).read()+s[i:])
PY
  g=""; for p in "$@"; do g="$g -G $p"; done
  yosys -q -l $d/yosys.log -p "read_slang --single-unit --allow-use-before-declare --top three_sipp_es_core -D SYNTHESIS $def $g -G BTB_BITS=2 -G BHT_BITS=5 -I $d/rtl/common -I $d/rtl $d/rtl/common/three_sipp_esr_pkg.sv $(ls $d/rtl/common/*.sv | grep -v _pkg | tr '\n' ' ') $d/rtl/three_sipp_esr_core.sv; prep -flatten -top three_sipp_es_core; chformal -lower; memory_map -formal; opt -full; async2sync; dffunmap; opt_clean; write_smt2 -wires $d/m.smt2" > /dev/null 2>&1 || { echo "$n: ELABORATION FAILED"; grep -m3 -i error $d/yosys.log; bad=1; return; }
  if [ "$want" = COVER ]; then yosys-smtbmc --noprogress -s $S -c -t 14 $d/m.smt2 > $d/cover.txt 2>&1; echo "$n: $(grep -c 'Reached cover' $d/cover.txt) reached, $(grep -c 'Unreached cover' $d/cover.txt) not reached"; grep 'Unreached cover' $d/cover.txt && bad=1; rm -f $d/m.smt2; return; fi
  yosys-smtbmc --noprogress -s $S -t $((want == 0 ? 10 : K+2)) $d/m.smt2 > $d/base.txt 2>&1; b=$(grep -oE 'Status: \w+' $d/base.txt | tail -1)
  yosys-smtbmc --noprogress -s $S -i -t $K $d/m.smt2 > $d/ind.txt 2>&1; i=$(grep -oE 'Status: \w+' $d/ind.txt | tail -1); rm -f $d/m.smt2
  r=0; [ "$b $i" = "Status: PASSED Status: PASSED" ] && r=1
  echo "$n: $([ $r = 1 ] && echo PROVED || echo FAIL) (base ${b#Status: }, induction ${i#Status: }, k=$K; expected $([ $want = 1 ] && echo PROVED || echo FAIL)) $(grep -ohE 'Assert failed in .*' $d/base.txt | sed 's/.*: //' | sort -u | tr '\n' ' ')"; [ $r = $want ] || bad=1; }
C="SECURE=1 ZB=0 DEBUG=0 TRIGGERS=0 HPM=0 NPMP=0 FAST_DIV=1 SMALL=1 BTB_TGTW=19 BTB_TAGW=11"
one default 1 "" "" "" SECURE=0
one secure 1 "" "" "" SECURE=1
one secure_user_traps 1 "" "" "" SECURE=1 USER_TRAPS=1
one compact 1 "" "" "" $C
one cover COVER "-D FV_COVER" "" "" SECURE=1
one fault_fields 0 "" "({i[19:14], i[11:7]} == 11'd0)" "!i[14]" SECURE=0          # as before the fix
one fault_funct3 0 "" "(i[13:12] != 2'b00) ? csr_exists" "(i[14:12] != 3'b000) ? csr_exists" SECURE=0
exit $bad
