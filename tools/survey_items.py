"""Survey how widely 8-bit item ids reach in the FF6 disassembly.

Counts code lines (per module) that reference the inventory RAM, the item
tables, and item-id event commands.  Usage: python3 -I survey_items.py <src_dir>
"""
import collections
import os
import re
import sys

src = sys.argv[1]
PATTERNS = {
    "inventory ids $1869": re.compile(r"\$(00)?1869\b"),
    "inventory qty $1969": re.compile(r"\$(00)?1969\b"),
    "ItemProp table": re.compile(r"\bItemProp\b"),
    "ItemName table": re.compile(r"\bItemName\b"),
    "ItemDesc": re.compile(r"\bItemDesc"),
    "char equipment ($161f-$1624 etc)": re.compile(r"\$(00)?16(1[fF]|2[0-4])\b"),
    "battle inventory (wInventory/w7e2686..)": re.compile(r"\b(wInventory\w*|w7e268[6-9a-f]\w*)\b"),
}
counts = collections.defaultdict(collections.Counter)
examples = collections.defaultdict(list)
for root, _, files in os.walk(src):
    for f in files:
        if not f.endswith((".asm", ".inc")):
            continue
        mod = os.path.relpath(os.path.join(root, f), src).split(os.sep)[0]
        for n, line in enumerate(open(os.path.join(root, f), errors="replace"), 1):
            code = line.split(";")[0]
            if not code.strip() or code.strip().startswith((".word", ".byte", ".addr", ".faraddr")):
                continue
            for name, pat in PATTERNS.items():
                if pat.search(code):
                    counts[name][mod] += 1
                    if len(examples[name]) < 3:
                        examples[name].append(f"{mod}/{f}:{n}: {code.strip()}")
for name in PATTERNS:
    total = sum(counts[name].values())
    print(f"{name}: {total}  " + ", ".join(f"{m}={c}" for m, c in counts[name].most_common()))
    for e in examples[name]:
        print("    " + e)
