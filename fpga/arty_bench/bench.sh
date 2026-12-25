#!/usr/bin/env bash
# ./bench.sh [-b coremark|dhrystone] [-f CLK_MHZ]
# Builds the bitstream, programs the Arty A7-100T, captures the UART report and
# appends a line to results/<benchmark>.csv. Default clock: 20 MHz.
set -uo pipefail
cd "$(dirname "$0")"
BENCH=coremark; MHZ=20
while getopts b:f: o; do case $o in b) BENCH=$OPTARG;; f) MHZ=$OPTARG;; *) exit 1;; esac; done
case $BENCH in
  coremark) KEY=CoreMark/MHz;;
  dhrystone) KEY=DMIPS/MHz;;
  *) echo "unknown benchmark $BENCH"; exit 1;;
esac
command -v vivado >/dev/null || { echo "vivado not on PATH (source settings64.sh)"; exit 1; }
UART=${UART:-$(scripts/find_uart.sh)} || exit 1
[ -r "$UART" ] || { echo "No permission for $UART: sudo usermod -aG dialout \$USER, then log in again"; exit 1; }
MEM=prebuilt/$BENCH.mem
# the CoreMark timer constant is compiled in, so another clock needs new firmware
if [ $BENCH = coremark ] && [ $MHZ != 20 ]; then
  sw/build_coremark.sh $((1100*MHZ/25)) $MHZ build/coremark_$MHZ.mem || exit 1
  MEM=build/coremark_$MHZ.mem
fi
B=build/${MHZ}MHz_$BENCH; LOG=results/${BENCH}_${MHZ}MHz.uart.log; SUM=results/$BENCH.csv; mkdir -p results $B
[ -f $SUM ] || echo "date,clk_mhz,score_per_mhz,score,wns_ns,status" > $SUM
echo "Building (log: build_$BENCH.log)"
vivado -mode batch -nojournal -log build_$BENCH.log -source scripts/build.tcl -tclargs $MEM $MHZ _$BENCH > /dev/null
[ $? = 0 ] && [ -f $B/core.bit ] || { grep -m5 '^ERROR' build_$BENCH.log; echo BUILD_FAILED; exit 1; }
WNS=$(grep -ho 'WNS=[-0-9.]*' build_$BENCH.log | tail -1 | cut -d= -f2)
stty -F "$UART" 115200 raw -echo -hupcl || exit 1
: > $LOG; cat "$UART" > $LOG & CAT=$!; trap 'kill $CAT 2>/dev/null' EXIT
vivado -mode batch -nojournal -log program_$BENCH.log -source scripts/program.tcl -tclargs $B/core.bit > /dev/null \
  || { grep -m5 '^ERROR' program_$BENCH.log; echo PROGRAM_FAILED; exit 1; }
echo "Running (up to 120 s)"
for i in $(seq 120); do grep -q "$KEY *:" $LOG && break; sleep 1; done
sleep 1
PER=$(tr -d '\r' < $LOG | awk -F': *' -v k="$KEY" 'index($0,k)==1{v=$2} END{print v}')
if [ -z "$PER" ]; then TOT=""; S=NO_OUTPUT
else TOT=$(awk "BEGIN{printf \"%.1f\", $PER*$MHZ}"); S=CHECK_LOG; grep -q 'Correct operation validated' $LOG && S=PASS; fi
echo "$(date '+%F %T'),$MHZ,$PER,$TOT,$WNS,$S" >> $SUM
column -s, -t $SUM
[ $S = PASS ]
