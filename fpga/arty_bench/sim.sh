#!/usr/bin/env bash
# ./sim.sh [coremark|dhrystone]   run the benchmark SoC in Verilator (no board needed)
set -euo pipefail
D=$(cd "$(dirname "$0")" && pwd); R=$D/../..; B=${1:-coremark}; O=$D/build/sim
mkdir -p $O; cp $D/prebuilt/$B.mem $O/firmware.mem
SRC=""; I=""; while read -r f; do SRC="$SRC $R/$f"; I="$I -I$R/$(dirname $f)"; done < $D/files.f
verilator --binary --timing --top tb -Wno-fatal $I --Mdir $O/obj -o sim $SRC $D/rtl/arty_soc.sv $D/sim/tb.sv > $O/verilate.log 2>&1 || { grep -m10 %Error $O/verilate.log; exit 1; }
cd $O && ./obj/sim
