"""Find strings in the GBA ROM in the name encoding (A=$20, a=$3A, 0=$54, space=$FF).

Usage: python3 -I gba_text_find.py <gba> <string>...
Prints every occurrence with the bytes around it (decoded).
"""
import sys

g = open(sys.argv[1], "rb").read()


def enc(s):
    out = bytearray()
    for c in s:
        if "A" <= c <= "Z":
            out.append(0x20 + ord(c) - ord("A"))
        elif "a" <= c <= "z":
            out.append(0x3A + ord(c) - ord("a"))
        elif "0" <= c <= "9":
            out.append(0x54 + ord(c) - ord("0"))
        elif c == " ":
            out.append(0xFF)
        else:
            raise SystemExit(f"no code for {c!r}")
    return bytes(out)


def dec(b):
    s = ""
    for c in b:
        if 0x20 <= c < 0x3A:
            s += chr(c - 0x20 + ord("A"))
        elif 0x3A <= c < 0x54:
            s += chr(c - 0x3A + ord("a"))
        elif 0x54 <= c < 0x5E:
            s += chr(c - 0x54 + ord("0"))
        elif c == 0xFF:
            s += " "
        else:
            s += f"<{c:02X}>"
    return s


for s in sys.argv[2:]:
    e = enc(s)
    i = g.find(e)
    hits = 0
    while i >= 0 and hits < 8:
        print(f"{s!r} @ {i:#08x}: ...{dec(g[i - 24:i])}[{dec(g[i:i + len(e)])}]{dec(g[i + len(e):i + len(e) + 24])}")
        hits += 1
        i = g.find(e, i + 1)
    if hits == 0:
        print(f"{s!r}: not found")
