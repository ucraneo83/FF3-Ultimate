"""Compare SNES FF6 data tables with their GBA Advance counterparts, entry by entry.

Usage: python3 -I gba_diff_tables.py <snes.sfc> <gba.gba> <assets_text_dir>
"""
import os
import sys

snes = open(sys.argv[1], "rb").read()
gba = open(sys.argv[2], "rb").read()
text_dir = sys.argv[3]


def names(fname):
    out = []
    for line in open(os.path.join(text_dir, fname)):
        if line.startswith("#text:"):
            out.append(line[6:].strip())
    return out


# name, snes offset, gba offset, entry size, entries, name list
TABLES = [
    ("item_prop", 0x185000, 0x62CC64, 30, 256, "item_name.en.txt"),
    ("magic_prop", 0x046AC0, 0x62BC34, 14, 256, "magic_name.en.txt"),
    ("genju_prop", 0x186E00, 0x62A480, 11, 27, "genju_name.en.txt"),
    ("char_prop", 0x2D7CA0, 0x62ACAC, 22, 64, None),
    ("monster_prop", 0x0F0000, 0x73798A, 32, 384, "monster_name.en.txt"),
    ("monster_items", 0x0F3000, 0x71BB9C, 4, 384, "monster_name.en.txt"),
    ("shop_prop", 0x047AC0, 0x62A000, 9, 128, None),
]

for tname, so, go, size, count, nfile in TABLES:
    nm = names(nfile) if nfile else []
    diffs = []
    for i in range(count):
        a = snes[so + i * size: so + (i + 1) * size]
        b = gba[go + i * size: go + (i + 1) * size]
        if a != b:
            nbytes = sum(x != y for x, y in zip(a, b))
            diffs.append((i, nbytes))
    print(f"== {tname}: {len(diffs)} of {count} entries differ")
    for i, n in diffs[:60]:
        label = nm[i] if i < len(nm) else ""
        print(f"   {i:3d} ${i:03X} {label:20s} {n} bytes")
    if len(diffs) > 60:
        print(f"   ... {len(diffs) - 60} more")
    # what follows the table on the GBA side (possible extra entries)
    tail = gba[go + count * size: go + count * size + size * 2]
    print(f"   gba after table: {tail.hex()}")
