"""List code sites that touch item ids, with their enclosing routine.

Usage: python3 -I item_sites.py <src_dir> <module> [pattern ...]
Default patterns: inventory ids/qty ($1869/$1969), ItemProp, ItemName,
GetItemPropPtr, equipment slots ($161f-$1624 and wCharProp equip fields).
"""
import os
import re
import sys

src, module = sys.argv[1], sys.argv[2]
PRESETS = {
    # stores into inventory ids/quantities, and any equipment-slot access
    "writes": [r"st[axyz]\s+\$(00)?1869", r"st[axyz]\s+\$(00)?1969", r"\$(00)?1869,x",
               r"\$(00)?16(1[fF]|2[0-4])\b", r"\$(00)?1869\+"],
}
pats = PRESETS.get(sys.argv[3]) if len(sys.argv) > 3 and sys.argv[3] in PRESETS else sys.argv[3:]
pats = pats or [r"\$(00)?1869\b", r"\$(00)?1969\b", r"\bItemProp\b", r"\bItemName\b",
                        r"\bGetItemPropPtr\b", r"\$(00)?16(1[fF]|2[0-4])\b"]
rx = re.compile("|".join(f"(?:{p})" for p in pats))
label_rx = re.compile(r"^(\.proc\s+(\w+)|(\w+):)")
for root, _, files in sorted(os.walk(os.path.join(src, module))):
    for f in sorted(files):
        if not f.endswith(".asm"):
            continue
        cur = "?"
        for n, line in enumerate(open(os.path.join(root, f), errors="replace"), 1):
            m = label_rx.match(line)
            if m:
                cur = m.group(2) or m.group(3)
            code = line.split(";")[0]
            if rx.search(code) and not code.strip().startswith((".word", ".byte", ".addr")):
                print(f"{f}:{n} [{cur}] {line.strip()[:70]}")
