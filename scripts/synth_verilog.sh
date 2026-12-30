#!/bin/sh
# ----------------------------------------------------------------------
# Leaf project
# developed by: Daniel Santos
# module: Convert leaf_soc from an analysed flat directory into Verilog
# 2026
# ----------------------------------------------------------------------

set -e

dir=$1
out=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
shift 2

cd "$dir"
if ! ghdl --synth --workdir=lib --out=verilog "$@" leaf_soc > "$out.tmp" 2> synth.log; then
    tail -20 synth.log >&2
    exit 1
fi
mv "$out.tmp" "$out"
