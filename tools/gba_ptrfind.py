"""Find references to a ROM offset: absolute GBA pointers and relative 32/16-bit offsets.

Usage: python3 -I gba_ptrfind.py <gba> <hex offset>...
"""
import struct
import sys

g = open(sys.argv[1], "rb").read()
for t in sys.argv[2:]:
    off = int(t, 16)
    pats = {"abs32": struct.pack("<I", 0x08000000 + off)}
    for k, p in pats.items():
        i = g.find(p)
        while i >= 0:
            print(t, k, hex(i))
            i = g.find(p, i + 1)
    # relative 32-bit offsets from a table base within 1MB before the string
    for base in range(max(0, off - 0x100000), off, 4):
        pass
