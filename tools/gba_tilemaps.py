#!/usr/bin/env python3
"""Copy FF6 Advance's map tilemaps (sub_tilemap, SNES LZSS format) from the
user's own GBA ROM.  New tilemaps (ids 350+) are written byte for byte as
compressed blobs; existing ids are compared with the SNES ones after
decompression.

Output is ripped game data: write it under build/ or an untracked assets dir,
never commit it.

Usage: python3 -I gba_tilemaps.py <out_dir> [--compare]
"""
import os
MAIN = os.environ.get("FF6_MAIN", os.path.expanduser("~/ff6-main"))   # vanilla (main branch) build, see tools/build_gba.sh
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ff6_lzss import decode_lzss  # noqa: E402

GBA = os.path.expanduser("~/ff6a.gba")
SNES = os.path.join(MAIN, "build/en/rom/ff6-en.sfc")
GBA_PTRS = 0x7FF3FC          # 3-byte offsets from the GBA SubTilemap base
SNES_PTRS, SNES_BASE = 0x19CD90, 0x19D1B0
SNES_COUNT = 350


def ptrs(rom, at, n):
    return [int.from_bytes(rom[at + 3 * i:at + 3 * i + 3], "little") for i in range(n)]


def main():
    out = sys.argv[1]
    g, s = open(GBA, "rb").read(), open(SNES, "rb").read()
    sp = ptrs(s, SNES_PTRS, SNES_COUNT + 1)
    # the GBA table runs until a non-increasing entry
    gp = ptrs(g, GBA_PTRS, 512)
    n = 1
    while gp[n] > gp[n - 1]:
        n += 1
    gp = gp[:n]
    count = n - 1
    # locate the GBA base: the first SNES tilemap blob
    first = s[SNES_BASE:SNES_BASE + sp[1]]
    base = g.find(first)
    assert base >= 0 and g.find(first, base + 1) < 0, "GBA SubTilemap base not unique"
    print(f"GBA SubTilemap base {base:#x}, {count} tilemaps (SNES {SNES_COUNT})")

    def blob(rom, b, p, i):
        return rom[b + p[i]:b + p[i + 1]]
    os.makedirs(out, exist_ok=True)
    for i in range(SNES_COUNT, count):
        data = blob(g, base, gp, i)
        raw = decode_lzss(data)
        with open(os.path.join(out, f"sub_tilemap_{i:03d}.lz"), "wb") as f:
            f.write(data)
        print(f"  new {i}: {len(data)} bytes compressed, {len(raw)} decompressed")
    if "--compare" in sys.argv:
        diff = []
        for i in range(SNES_COUNT):
            a = decode_lzss(blob(s, SNES_BASE, sp, i))
            b = decode_lzss(blob(g, base, gp, i))
            if a != b:
                nd = sum(x != y for x, y in zip(a, b)) + abs(len(a) - len(b))
                diff.append((i, nd))
        print("existing tilemaps that differ after decompression:", diff)


if __name__ == "__main__":
    main()
