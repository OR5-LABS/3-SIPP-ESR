#!/usr/bin/env bash
# sw/build_coremark.sh [iterations] [CLK_MHZ] [out.mem]     (GCC 14.2.0 used for published figures)
set -euo pipefail
A=$(cd "$(dirname "$0")/.." && pwd); CM=$A/sw/coremark; IT=${1:-1100}; MHZ=${2:-20}
OUT=${3:-$A/prebuilt/coremark.mem}; case $OUT in /*) ;; *) OUT=$A/$OUT;; esac
F="-O3 -funroll-all-loops -finline-limit=10000 --param max-inline-insns-auto=200 -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2"; ARCH=rv32imc_zicsr; O=$A/build/sw; mkdir -p $O "$(dirname $OUT)"
riscv-none-elf-gcc -march=$ARCH -mabi=ilp32 $F -nostdlib -ffreestanding -Wl,--no-relax -I$CM -I$CM/barebones \
  -DITERATIONS=$IT -DPERFORMANCE_RUN=1 -DHAS_FLOAT=0 -DHAS_TIME_H=0 -DUSE_CLOCK=0 -DHAS_STDIO=0 -DHAS_PRINTF=0 \
  -DMAIN_HAS_NOARGC=1 -DMEM_METHOD=MEM_STACK -DCLOCKS_PER_SEC=$((MHZ*1000000)) \
  -DFLAGS_STR="\"-march=$ARCH $F\"" -DCOMPILER_FLAGS="\"-march=$ARCH $F\"" \
  -T $CM/coremark.ld $CM/cm_start.S $CM/core_{list_join,main,matrix,state,util}.c $CM/barebones/{core_portme,ee_printf}.c \
  -lc -lgcc -o $O/coremark.elf
riscv-none-elf-objcopy -O binary -j .text -j .data $O/coremark.elf $O/coremark.bin
python3 -c 'import sys,struct;d=open(sys.argv[1],"rb").read();assert len(d)<=65536;d+=b"\0"*(65536-len(d));open(sys.argv[2],"w").write("".join("%08x\n"%w for (w,) in struct.iter_unpack("<I",d)))' $O/coremark.bin $OUT
