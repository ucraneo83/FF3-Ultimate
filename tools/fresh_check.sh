#!/bin/bash
# tools/fresh_check.sh <ff6 advance.gba> [folder] : before a release: does a fresh clone of HEAD, built with the README's
# commands, give the same ROM as this work tree? (generated files here can be older than their generators)
#
# Needs both SNES ROMs in vanilla/ (ff3us-1.1.sfc, ff6-jp-1.0.sfc). About 5 minutes. The clone is left in
# [folder] (default build/fresh) when the ROMs differ, else deleted.
set -e
GBA=$(readlink -f "$1"); [ -f "$GBA" ] || { echo "usage: tools/fresh_check.sh <ff6 advance.gba> [folder]"; exit 1; }
cd "$(dirname "$0")/.."
ROOT=$(pwd); OUT=${2:-$ROOT/build/fresh}; ROM=build/en/rom/ff6-en.sfc
[ ! -e "$OUT" ] || { echo "$OUT exists: look at it and delete it first"; exit 1; }
git diff --quiet HEAD -- src tools cfg test Makefile || { echo "uncommitted changes in the code: commit first"; exit 1; }
git clone -q --no-hardlinks "$ROOT" "$OUT"
cd "$OUT"
git checkout -q "$(git -C "$ROOT" rev-parse HEAD)"
git -c protocol.file.allow=always -c submodule.tools/romtools.url="$ROOT/tools/romtools" submodule update -q --init || true
cp "$ROOT/vanilla/ff3us-1.1.sfc" "$ROOT/vanilla/ff6-jp-1.0.sfc" vanilla/
make rip > rip.log 2>&1 || { tail -5 rip.log; exit 1; }
tools/build_gba.sh "$GBA" > gen.log 2>&1 || { tail -5 gen.log; exit 1; }
make ROM_VERSION=1 > make.log 2>&1 || { tail -5 make.log; exit 1; }
crc() { python3 -c 'import sys,zlib; print("%08X" % zlib.crc32(open(sys.argv[1], "rb").read()))' "$1"; }
A=$(crc "$ROOT/$ROM"); B=$(crc "$ROM")
echo "work tree $A, fresh clone $B"
[ "$A" = "$B" ] || { echo "DIFFERENT: run tools/build_gba.sh here again and rebuild; compare assets/ with $OUT/assets"; exit 1; }
cd "$ROOT"; git worktree prune; rm -rf "$OUT"
echo "same ROM"
