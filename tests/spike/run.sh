#!/usr/bin/env bash
# run.sh <spike source> <spike build> <work dir> <first seed> <seeds> <instructions> [plant]
# 3-SIPP-ESR against Spike (linked as a library) with random programs, three configurations: default,
# SECURE=1, compact. With "plant": instead, one bug at a time in a copy of the RTL; each must be found.
# IMMEDIATE=0 only counts interrupts that are taken one instruction late (programs/irq_window.S).
# programs/*.S are for <work dir>/<configuration>/directed.
set -uo pipefail
S=$(realpath "$1") B=$(realpath "$2") W=$(mkdir -p "$3" && realpath "$3") a=$4 n=$5 N=$6; H=$(cd "$(dirname "$0")" && pwd); export OBJCACHE=
one(){ # name, configuration d|s|c, RTL
  local L="$3/common/three_sipp_esr_pkg.sv $(ls $3/common/*.sv | grep -v _pkg | tr '\n' ' ') $3/three_sipp_esr_core.sv" G D
  case $2 in d) G="-GSECURE=0" D="-DSECURE=0";; s) G="-GSECURE=1" D="-DSECURE=1";;
    c) G="-GSECURE=1 -GZB=0 -GDEBUG=0 -GTRIGGERS=0 -GHPM=0 -GNPMP=0 -GFAST_DIV=1 -GSMALL=1 -GBTB_TGTW=19 -GBTB_TAGW=11" D="-DSECURE=1 -DCPT=1";; esac
  bash "$H/build.sh" "$S" "$B" "$W/$1" "$H" "$G -I$3 -I$3/common $L" "$D" && { echo "== $1"; "$W/$1/sim" $a $n $N; }; }
R=$(realpath "$H/../../rtl")
if [ "${7:-}" = plant ]; then python3 "$H/plant.py" "$R" "$W/rtl" | while read -r b c; do one $b $c "$W/rtl/$b" 2>&1 < /dev/null | grep -aE '^==|^OK|DIFFERENCE seed' | head -2; done
else one default d "$R"; one secure s "$R"; one compact c "$R"; fi
