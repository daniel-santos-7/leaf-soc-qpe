#!/usr/bin/env python3
# ----------------------------------------------------------------------
# Leaf project
# developed by: Daniel Santos
# module: Yosys structural check of leaf_soc in both QPE_IF modes
# 2026
# ----------------------------------------------------------------------

import re
import subprocess
import sys

SCRIPT = [
    "ghdl --workdir={libdir} -gQPE_IF_COP={cop} -gRAM1_EN=true -gRAM1_MACRO=true leaf_soc",
    "hierarchy -top leaf_soc",
    "proc",
    "flatten",
    "opt -full",
    "select -assert-none t:$dlatch t:$adlatch t:$sr t:$dlatchsr",
    "check -assert",
    "stat",
]


def last(pattern, text):
    found = re.findall(pattern, text, re.MULTILINE)
    return found[-1].strip() if found else "?"


def main():
    libdir, workdir = sys.argv[1], sys.argv[2]
    for mode, cop in (("COP", "true"), ("MMIO", "false")):
        ys = f"{workdir}/{mode}.ys"
        log = f"{workdir}/{mode}.log"
        with open(ys, "w") as f:
            f.write("\n".join(SCRIPT).format(libdir=libdir, cop=cop) + "\n")
        result = subprocess.run(["yosys", "-m", "ghdl", "-q", "-l", log, ys],
                                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        with open(log) as f:
            text = f.read()
        if result.returncode != 0:
            sys.stderr.write("\n".join(text.splitlines()[-20:]) + "\n")
            sys.exit(1)
        problems = last(r"^.*problems.*$", text)
        srams = last(r"^\s+(\d+)\s+sram_dp$", text)
        bits = last(r"^\s*(\d+)\s+memory bits", text)
        print(f"{mode:<5} {problems} {srams} sram_dp, {bits} memory bits")


if __name__ == "__main__":
    main()
