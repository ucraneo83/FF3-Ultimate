"""Look for the GBA script's code->glyph table (codes are frequency-ordered: 1=e 2=t 3=o 4=a ...).

Usage: python3 -I gba_findtbl.py <gba>
Relative match: an array (element size 1/2/4) whose entries for "etoanrish" differ by the
same amounts as the letters themselves (any constant glyph offset).
"""
import sys

import numpy as np

raw = open(sys.argv[1], "rb").read()
word = "etoanrish"
d = [ord(c) - ord(word[0]) for c in word]
for size, dt in ((1, "u1"), (2, "<u2"), (4, "<u4")):
    for phase in range(size):
        buf = raw[phase:]
        buf = buf[: len(buf) // size * size]
        a = np.frombuffer(buf, dtype=dt).astype(np.int64)
        n = len(a) - len(d)
        mask = np.ones(n, dtype=bool)
        for k, v in enumerate(d[1:], 1):
            mask &= (a[k:n + k] - a[:n]) == v
        for i in np.nonzero(mask)[0][:8]:
            off = phase + int(i) * size - size  # table start (code 0)
            print(f"size {size} table @ {off:#08x}: code1={int(a[i]):#x}", raw[off:off + 16 * size].hex())
