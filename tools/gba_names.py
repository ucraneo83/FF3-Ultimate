"""Dump fixed-length name lists from the GBA ROM (encoding: A=$20, a=$3A, space=$FF).

Usage: python3 -I gba_names.py <gba> <hint_offset> <entry_size> [icon]
Walks backwards/forwards from the hint while entries look like names, prints them.
"""
import sys

g = open(sys.argv[1], "rb").read()
hint = int(sys.argv[2], 16)
size = int(sys.argv[3])
icon = len(sys.argv) > 4  # first byte of each entry is an icon


def ch(c):
    if 0x20 <= c < 0x3A:
        return chr(c - 0x20 + ord("A"))
    if 0x3A <= c < 0x54:
        return chr(c - 0x3A + ord("a"))
    if 0x54 <= c < 0x5E:
        return chr(c - 0x54 + ord("0"))
    if c == 0xFF:
        return " "
    return f"<{c:02X}>"


def plausible(e):
    body = e[1:] if icon else e
    letters = sum(1 for c in body if 0x20 <= c < 0x5E)
    other = sum(1 for c in body if not (0x20 <= c < 0x5E or c == 0xFF or 0x5E <= c < 0x80))
    return letters >= 1 and other == 0 or all(c == 0xFF for c in body)


start = hint
while start - size >= 0 and plausible(g[start - size:start]):
    start -= size
end = hint
while plausible(g[end:end + size]):
    end += size
n = (end - start) // size
print(f"list {start:#x}-{end:#x}: {n} entries of {size} bytes")
for i in range(n):
    e = g[start + i * size:start + (i + 1) * size]
    print(f"{i:3d} ${i:03X} " + (f"[{e[0]:02X}] " if icon else "") + "".join(ch(c) for c in (e[1:] if icon else e)))
