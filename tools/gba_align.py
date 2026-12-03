"""Align an SNES text file (assets/text/*.en.txt) with the decoded GBA script.

Usage: python3 -I gba_align.py <script.txt> <snes text file>...
For each SNES entry whose text (letters/digits only, lowercased) equals a GBA string,
note gba_index - snes_index; print the most common offsets with their first/last hit.
"""
import collections
import re
import sys


def norm(s):
    s = re.sub(r"\{[^}]*\}", " ", s)
    return re.sub(r"[^a-z0-9]", "", s.lower())


def snes_entries(path):
    out, cur = [], None
    for line in open(path, encoding="utf-8"):
        line = line.rstrip("\n")
        if line.startswith("#text"):
            cur = []
            out.append(cur)
        elif cur is not None and line and not line.startswith("#"):
            cur.append(line)
    return ["".join(e) for e in out]


gba = {}
for line in open(sys.argv[1], encoding="utf-8"):
    i, _, t = line.rstrip("\n").partition("\t")
    k = norm(t)
    if len(k) >= 3:
        gba.setdefault(k, []).append(int(i))

for path in sys.argv[2:]:
    ent = snes_entries(path)
    offs = collections.defaultdict(list)
    for si, t in enumerate(ent):
        for gi in gba.get(norm(t), []):
            offs[gi - si].append(si)
    best = sorted(offs.items(), key=lambda kv: -len(kv[1]))[:4]
    print(f"{path.split('/')[-1]}: {len(ent)} entries")
    for off, sis in best:
        print(f"   offset {off:+5d}: {len(sis):4d} hits, snes {sis[0]}..{sis[-1]} -> gba {sis[0] + off}..{sis[-1] + off}")
