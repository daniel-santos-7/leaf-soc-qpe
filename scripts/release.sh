#!/bin/sh
# ----------------------------------------------------------------------
# Leaf project
# developed by: Daniel Santos
# module: Release package: flat VHDL, Verilog netlist, manifest and checksums
# 2026
# ----------------------------------------------------------------------

set -e

out=$1
version=$2
flat=$3
vlog=$4
generics=$5

stage=$(dirname "$vlog")/stage

rm -rf "$stage"
mkdir -p "$stage"
for f in $(cat "$flat/files.f"); do
    cp "$flat/$f" "$stage/"
done
cp "$flat/files.f" "$stage/"
cp "$vlog" "$stage/leaf_soc.v"
{
    echo "version  $version"
    echo "commit   $(git rev-parse HEAD)"
    echo "top      leaf_soc"
    echo "netlist  leaf_soc.v"
    echo "sources  files.f, in analysis order"
    echo "generics $generics"
    echo "sram_dp  black box, one per RAM1 macro"
} > "$stage/MANIFEST"
(cd "$stage" && sha256sum MANIFEST leaf_soc.v files.f $(cat files.f) > SHA256SUMS)
(cd "$stage" && tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="@$(git log -1 --format=%ct)" \
    -cf - MANIFEST SHA256SUMS leaf_soc.v files.f $(cat files.f)) | gzip -n > "$out.tmp"
mv "$out.tmp" "$out"
