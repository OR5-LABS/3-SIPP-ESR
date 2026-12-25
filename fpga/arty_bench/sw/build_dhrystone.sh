#!/usr/bin/env bash
# sw/build_dhrystone.sh   Dhrystone 2.1, no inlining. Cycle-based, so valid at any clock.
set -euo pipefail
A=$(cd "$(dirname "$0")/.." && pwd); D=$A/sw/dhrystone; O=$A/build/sw; mkdir -p $O $A/prebuilt
F="-O3 -fno-inline -mbranch-cost=1 -fno-code-hoisting -fno-if-conversion2"; ARCH=rv32im_zicsr
riscv-none-elf-gcc -march=$ARCH -mabi=ilp32 $F -nostartfiles -fno-pic -I$D -DNUMBER_OF_RUNS=500000 \
  -DCOMPILER_FLAGS="\"-march=$ARCH $F\"" -T $D/link.ld $D/start.S $D/dhry_1.c $D/dhry_2.c $D/dhry_port_arty.c -o $O/dhrystone.elf
riscv-none-elf-objcopy -O binary -j .text -j .data $O/dhrystone.elf $O/dhrystone.bin
python3 -c 'import sys,struct;d=open(sys.argv[1],"rb").read();assert len(d)<=65536;d+=b"\0"*(65536-len(d));open(sys.argv[2],"w").write("".join("%08x\n"%w for (w,) in struct.iter_unpack("<I",d)))' $O/dhrystone.bin $A/prebuilt/dhrystone.mem
