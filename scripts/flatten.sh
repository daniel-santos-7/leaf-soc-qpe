#!/bin/sh
# ----------------------------------------------------------------------
# Leaf project
# developed by: Daniel Santos
# module: Copy the sources listed in order into one flat directory
# 2026
# ----------------------------------------------------------------------

set -e

dir=$1
list=$2

rm -rf "$dir"
mkdir -p "$dir/lib"
for f in $(cat "$list"); do
    b=$(basename "$f")
    if [ -e "$dir/$b" ]; then
        echo "$dir/files.f: duplicate file name $b" >&2
        exit 1
    fi
    cp "$f" "$dir/$b"
    echo "$b" >> "$dir/files.f.tmp"
done
mv "$dir/files.f.tmp" "$dir/files.f"
