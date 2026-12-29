#!/bin/sh
# ----------------------------------------------------------------------
# Leaf project
# developed by: Daniel Santos
# module: Elaboration order of leaf_soc, then the files it does not reach
# 2026
# ----------------------------------------------------------------------

set -e

out=$1
dir=$2
shift 2

rm -rf "$dir"
mkdir -p "$dir"
ghdl -i --workdir="$dir" "$@"
ghdl --elab-order -Wno-binding --workdir="$dir" leaf_soc > "$out.tmp"
for f in "$@"; do
    grep -qxF "$f" "$out.tmp" || echo "$f" >> "$out.tmp"
done
mv "$out.tmp" "$out"
