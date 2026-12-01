"""List addresses in the saved RAM area ($1600-$1FFF) never referenced by code.

Collects every literal address $1600-$1FFF (also $7e1xxx / $001xxx forms) in
code lines, marks it and the next byte (word access) as used, then prints the
unreferenced gaps. Indexed arrays show up as a base address followed by a gap,
so gaps must still be checked against the RAM map by hand.

Usage: python3 -I find_free_sram.py <src_dir> [min_gap]
"""
import os
import re
import sys

src = sys.argv[1]
min_gap = int(sys.argv[2]) if len(sys.argv) > 2 else 4
pat = re.compile(r"(?<![#<>])\$(?:7e|7E|00)?(1[6-9a-fA-F][0-9a-fA-F]{2})\b")  # skip #immediates
lo = int(sys.argv[3], 16) if len(sys.argv) > 3 else 0x1600
used = {}
for root, _, files in os.walk(src):
    for f in files:
        if not f.endswith((".asm", ".inc")):
            continue
        for n, line in enumerate(open(os.path.join(root, f), errors="replace"), 1):
            code = line.split(";")[0].strip()
            if not code or code.startswith((".word", ".byte", ".addr", ".faraddr", ".res")):
                continue
            for m in pat.finditer(code):
                a = int(m.group(1), 16)
                for b in (a, a + 1):
                    used.setdefault(b, f"{os.path.relpath(os.path.join(root, f), src)}:{n}")

gaps, start = [], None
for a in range(lo, 0x2000):
    if a not in used:
        start = a if start is None else start
    elif start is not None:
        gaps.append((start, a - 1)); start = None
if start is not None:
    gaps.append((start, 0x1FFF))
for s, e in gaps:
    if e - s + 1 >= min_gap:
        before = used.get(s - 1, "")
        print(f"${s:04X}-${e:04X} ({e - s + 1:3d} bytes)  after: ${s - 1:04X} used at {before}")
