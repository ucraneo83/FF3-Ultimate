"""Relative search: find a word under any constant code offset (1- or 2-byte codes).

Usage: python3 -I gba_relsearch.py <gba> <word>...   (use one case per word)
"""
import sys

import numpy as np

g = np.frombuffer(open(sys.argv[1], "rb").read(), dtype=np.uint8)
g16 = np.frombuffer(g.tobytes()[: len(g) // 2 * 2], dtype="<u2")

for w in sys.argv[2:]:
    d = [ord(b) - ord(a) for a, b in zip(w, w[1:])]
    for name, arr, step in (("8-bit", g.astype(np.int32), 1), ("16-bit even", g16.astype(np.int32), 2),
                            ("16-bit odd", np.frombuffer(g.tobytes()[1:(len(g) - 1) // 2 * 2 + 1], dtype="<u2").astype(np.int32), 2)):
        diff = arr[1:] - arr[:-1]
        mask = np.ones(len(diff) - len(d) + 1, dtype=bool)
        for k, v in enumerate(d):
            mask &= diff[k:len(diff) - len(d) + 1 + k] == v
        idx = np.nonzero(mask)[0][:6]
        for i in idx:
            base = int(arr[i]) - ord(w[0])
            off = i * step + (1 if name == "16-bit odd" else 0)
            print(f"{w!r} {name} @ {off:#08x}: code({w[0]})={int(arr[i]):#x} (offset {base:+#x})")
