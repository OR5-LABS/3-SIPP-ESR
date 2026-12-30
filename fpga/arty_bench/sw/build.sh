#!/usr/bin/env bash
# sw/build.sh coremark|dhrystone [-n iterations] [-f CLK_MHZ] [-a march] [-o out.mem]
# Published figures use xPack riscv-none-elf-gcc 14.2.0. CoreMark sources are the
# unmodified EEMBC files (md5 checked here); only port/ is ours.
set -euo pipefail
A=$(cd "$(dirname "$0")/.." && pwd); B=$1; shift
MHZ=100; ARCH=rv32im_zicsr; IT=""; OUT=$A/build/$B.mem
while getopts n:f:a:o: o; do case $o in n) IT=$OPTARG;; f) MHZ=$OPTARG;; a) ARCH=$OPTARG;; o) OUT=$OPTARG;; *) exit 1;; esac; done
GCC=${RISCV_PREFIX:-riscv-none-elf-}gcc; O=$(mktemp -d); trap 'rm -rf $O' EXIT; mkdir -p "$(dirname "$OUT")"
T="-mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2"
case $B in
coremark)
  C=$A/sw/coremark; (cd $C && md5sum -c --quiet coremark.md5)
  F="-O3 -funroll-all-loops -finline-limit=10000 --param max-inline-insns-auto=200 $T"
  IT=${IT:-$((MHZ*50))}          # over 10 s of run time, as the CoreMark rules require
  $GCC -march=$ARCH -mabi=ilp32 $F -nostdlib -ffreestanding -Wl,--no-relax -I$C -I$C/port \
    -DITERATIONS=$IT -DPERFORMANCE_RUN=1 -DHAS_FLOAT=0 -DHAS_TIME_H=0 -DUSE_CLOCK=0 -DHAS_STDIO=0 -DHAS_PRINTF=0 \
    -DMAIN_HAS_NOARGC=1 -DMEM_METHOD=MEM_STACK -DCLOCKS_PER_SEC=$((MHZ*1000000)) \
    -DFLAGS_STR="\"-march=$ARCH $F\"" -DCOMPILER_FLAGS="\"-march=$ARCH $F\"" \
    -T $C/port/coremark.ld $C/port/cm_start.S $C/core_{list_join,main,matrix,state,util}.c $C/port/{core_portme,ee_printf}.c \
    -lc -lgcc -o $O/a.elf;;
dhrystone)
  D=$A/sw/dhrystone; F="-O3 -fno-inline $T"
  $GCC -march=$ARCH -mabi=ilp32 $F -nostartfiles -fno-pic -I$D -DNUMBER_OF_RUNS=${IT:-1000000} \
    -DCOMPILER_FLAGS="\"-march=$ARCH $F\"" -T $D/link.ld $D/start.S $D/dhry_1.c $D/dhry_2.c $D/dhry_port_arty.c -o $O/a.elf;;
*) echo "unknown benchmark $B"; exit 1;;
esac
${GCC%gcc}objcopy -O binary -j .text -j .data $O/a.elf $O/a.bin
python3 -c 'import sys,struct;d=open(sys.argv[1],"rb").read();assert len(d)<=65536;d+=b"\0"*(65536-len(d));open(sys.argv[2],"w").write("".join("%08x\n"%w for (w,) in struct.iter_unpack("<I",d)))' $O/a.bin "$OUT"
echo "$OUT: $B $ARCH, $(stat -c %s $O/a.bin) bytes"
