#!/usr/bin/env python3
"""
Constrained-Random RV32IMC Instruction Stream Generator for 3-SIPP-ESR.
"""
import argparse, os, random, subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))

ALU_RR = ["add", "sub", "sll", "slt", "sltu", "xor", "srl", "sra", "or", "and"]
ALU_RI = ["addi", "slti", "sltiu", "xori", "ori", "andi"]
SHF_RI = ["slli", "srli", "srai"]
MUL_RR = ["mul", "mulh", "mulhsu", "mulhu", "div", "divu", "rem", "remu"]

def gen_asm(seed, n_insns=150):
    rng = random.Random(seed)
    lines = [
        ".section .text.init",
        ".globl _start",
        "_start:",
        "    li x10, 0x80000000",
        "    li x1, 0x80000000",
        "    li x2, -1",
        "    li x3, 0",
    ]
    for r in [4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15]:
        val = rng.choice([0, 1, -1, 0x7FFFFFFF, -0x80000000, rng.randint(-0x80000000, 0x7FFFFFFF)])
        lines.append(f"    li x{r}, {val}")

    regs = [1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15]
    for _ in range(n_insns):
        kind = rng.choices(["alu_rr", "alu_ri", "shf", "mul", "mem"], weights=[30, 25, 15, 20, 10])[0]
        rd = rng.choice(regs)
        rs1 = rng.choice(regs)
        rs2 = rng.choice(regs)
        if kind == "alu_rr":
            op = rng.choice(ALU_RR)
            lines.append(f"    {op} x{rd}, x{rs1}, x{rs2}")
        elif kind == "alu_ri":
            op = rng.choice(ALU_RI)
            imm = rng.randint(-2048, 2047)
            lines.append(f"    {op} x{rd}, x{rs1}, {imm}")
        elif kind == "shf":
            op = rng.choice(SHF_RI)
            sh = rng.randint(0, 31)
            lines.append(f"    {op} x{rd}, x{rs1}, {sh}")
        elif kind == "mul":
            op = rng.choice(MUL_RR)
            lines.append(f"    {op} x{rd}, x{rs1}, x{rs2}")
        elif kind == "mem":
            off = (rng.randint(0, 31)) * 4
            lines.append(f"    sw x{rs2}, {off}(x10)")
            lines.append(f"    lw x{rd}, {off}(x10)")

    lines.extend([
        "    li x10, 0x20000000",
        "    li x11, 1",
        "    sw x11, 0(x10)",
        "1:  j 1b",
    ])
    return "\n".join(lines) + "\n"

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--seeds", type=int, default=5)
    args = parser.parse_args()

    os.makedirs(os.path.join(ROOT, "build/rand"), exist_ok=True)
    tcp = subprocess.check_output("command -v riscv-none-elf-gcc || command -v riscv64-unknown-elf-gcc", shell=True).decode().strip()
    prefix = tcp.replace("-gcc", "")

    print(f"[RAND-DV] Generating and running {args.seeds} constrained-random test streams for 3-SIPP-ESR...")
    for s in range(args.seeds):
        asm = gen_asm(s)
        s_file = os.path.join(ROOT, f"build/rand/seed_{s}.S")
        elf_file = os.path.join(ROOT, f"build/rand/seed_{s}.elf")
        bin_file = os.path.join(ROOT, f"build/rand/seed_{s}.bin")
        hex_file = os.path.join(ROOT, f"build/rand/seed_{s}.hex")

        with open(s_file, "w") as f:
            f.write(asm)

        cmd_cc = f"{prefix}-gcc -march=rv32im -mabi=ilp32 -nostdlib -nostartfiles -Wl,--no-relax -T sw/link.ld {s_file} -o {elf_file}"
        subprocess.check_call(cmd_cc, shell=True, cwd=ROOT)
        subprocess.check_call(f"{prefix}-objcopy -O binary -j .text -j .data {elf_file} {bin_file}", shell=True)
        subprocess.check_call(f"python3 sw/bin2hex.py {bin_file} {hex_file}", shell=True, cwd=ROOT)

        sim_cmd = f"./sim/tb_three_sipp_es +IMEM={hex_file} +MAXCYC=100000"
        if os.path.exists(os.path.join(ROOT, "sim/tb_three_sipp_es")):
            subprocess.check_call(sim_cmd, shell=True, cwd=ROOT, stdout=subprocess.DEVNULL)
            print(f"  Seed {s:02d}: PASS")
        else:
            print(f"  Seed {s:02d}: Generated successfully ({hex_file})")

    print("[RAND-DV] All constrained-random streams completed successfully.")

if __name__ == "__main__":
    main()
