#!/usr/bin/env python3
# ----------------------------------------------------------------------
# Leaf project
# developed by: Daniel Santos
# module: RAM1 preload, one hex file per SRAM macro
# 2026
# ----------------------------------------------------------------------

import argparse
import os

parser = argparse.ArgumentParser(description="Split a RAM1 image into one $readmemh file per macro.")
parser.add_argument("image", help="raw program image (.bin)")
parser.add_argument("outdir", help="directory for ram1_<bank>_<lo|hi>.hex")
parser.add_argument("--banks", type=int, default=4)
parser.add_argument("--words", type=int, default=2048)
args = parser.parse_args()

with open(args.image, "rb") as f:
    data = f.read()

size = 4 * args.banks * args.words
if len(data) > size:
    raise SystemExit(f"ram1_hex: {args.image} is {len(data)} bytes, RAM1 holds {size}")
data = data.ljust(size, b"\0")

os.makedirs(args.outdir, exist_ok=True)
for bank in range(args.banks):
    for half, name in ((0, "lo"), (1, "hi")):
        with open(os.path.join(args.outdir, f"ram1_{bank}_{name}.hex"), "w") as f:
            for word in range(args.words):
                pos = 4 * (bank * args.words + word) + 2 * half
                f.write(f"{data[pos] | data[pos + 1] << 8:04x}\n")
