#!/bin/sh
# ----------------------------------------------------------------------
# Leaf project
# developed by: Daniel Santos
# module: Write stdin to a file only when its content changes
# 2026
# ----------------------------------------------------------------------

set -e

out=$1

cat > "$out.tmp"
if cmp -s "$out.tmp" "$out"; then
    rm -f "$out.tmp"
else
    mv "$out.tmp" "$out"
fi
