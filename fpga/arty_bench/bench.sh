#!/usr/bin/env bash
# ./bench.sh [-b coremark|dhrystone] [-f CLK_MHZ] [-a march]
# Builds firmware and bitstream, programs the Arty A7-100T, captures the UART report
# and appends a line to results/<benchmark>.csv. Needs Vivado and riscv-none-elf-gcc.
set -uo pipefail
cd "$(dirname "$0")"
BENCH=coremark; MHZ=80; ARCH=rv32im_zicsr
while getopts b:f:a: o; do case $o in b) BENCH=$OPTARG;; f) MHZ=$OPTARG;; a) ARCH=$OPTARG;; *) exit 1;; esac; done
case $BENCH in
  coremark) KEY=CoreMark/MHz;;
  dhrystone) KEY=DMIPS/MHz;;
  *) echo "unknown benchmark $BENCH"; exit 1;;
esac
command -v vivado >/dev/null || { echo "vivado not on PATH (source settings64.sh)"; exit 1; }
UART=${UART:-$(bash scripts/find_uart.sh)} || exit 1
[ -r "$UART" ] || { echo "No permission for $UART: sudo usermod -aG dialout \$USER, then log in again"; exit 1; }
T=${MHZ}MHz_${BENCH}_$ARCH; B=$PWD/build/$T; LOG=results/$T.uart.log; SUM=results/$BENCH.csv; mkdir -p results "$B"
bash sw/build.sh $BENCH -f $MHZ -a $ARCH -o "$B/fw.mem" || exit 1
[ -f $SUM ] || echo "date,march,clk_mhz,score_per_mhz,score,wns_ns,status" > $SUM
echo "Building (log: $B/build.log)"
vivado -mode batch -nojournal -log "$B/build.log" -source scripts/build.tcl -tclargs "$B/fw.mem" $MHZ "$B" > /dev/null
[ $? = 0 ] && [ -f "$B/core.bit" ] || { grep -m5 '^ERROR' "$B/build.log"; echo BUILD_FAILED; exit 1; }
WNS=$(grep -ho 'WNS=[-0-9.]*' "$B/build.log" | tail -1 | cut -d= -f2)
stty -F "$UART" 115200 raw -echo -hupcl || exit 1
: > $LOG; cat "$UART" > $LOG & CAT=$!; trap 'kill $CAT 2>/dev/null' EXIT
vivado -mode batch -nojournal -log "$B/program.log" -source scripts/program.tcl -tclargs "$B/core.bit" > /dev/null \
  || { grep -m5 '^ERROR' "$B/program.log"; echo PROGRAM_FAILED; exit 1; }
echo "Running (up to 120 s)"
for i in $(seq 120); do grep -q "$KEY *:" $LOG && break; sleep 1; done
sleep 1
PER=$(tr -d '\r' < $LOG | awk -F': *' -v k="$KEY" 'index($0,k)==1{v=$2} END{print v}')
if [ -z "$PER" ]; then TOT=""; S=NO_OUTPUT
else TOT=$(awk "BEGIN{printf \"%.1f\", $PER*$MHZ}"); S=CHECK_LOG; grep -q 'Correct operation validated' $LOG && S=PASS; fi
echo "$(date '+%F %T'),$ARCH,$MHZ,$PER,$TOT,$WNS,$S" >> $SUM
column -s, -t $SUM
[ $S = PASS ]
