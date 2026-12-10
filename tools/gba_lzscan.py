"""Scan the GBA ROM for BIOS LZ77 (type $10) blocks and relative-search inside them.

Usage: python3 -I gba_lzscan.py <gba> <word>...
For each 4-aligned offset with a plausible $10 header, decompress strictly; report
blocks where a word is found under a constant code offset (8-bit or 16-bit codes).
"""
import sys

g = open(sys.argv[1], "rb").read()
words = sys.argv[2:]


def lz77(src, pos):
    size = src[pos + 1] | src[pos + 2] << 8 | src[pos + 3] << 16
    if size < 0x100 or size > 0x100000:
        return None
    out = bytearray()
    p = pos + 4
    try:
        while len(out) < size:
            flags = src[p]
            p += 1
            for bit in range(8):
                if len(out) >= size:
                    break
                if flags & (0x80 >> bit):
                    b1, b2 = src[p], src[p + 1]
                    p += 2
                    n = (b1 >> 4) + 3
                    disp = ((b1 & 15) << 8 | b2) + 1
                    if disp > len(out):
                        return None
                    for _ in range(n):
                        out.append(out[-disp])
                else:
                    out.append(src[p])
                    p += 1
    except IndexError:
        return None
    return bytes(out[:size]), p - pos


def rel(buf, w, step):
    d = [ord(b) - ord(a) for a, b in zip(w, w[1:])]
    if step == 1:
        codes = buf
    else:
        codes = [buf[i] | buf[i + 1] << 8 for i in range(0, len(buf) - 1, 2)]
    hits = []
    for i in range(len(codes) - len(d)):
        if all(codes[i + k + 1] - codes[i + k] == v for k, v in enumerate(d)):
            hits.append((i * step, codes[i] - ord(w[0])))
            if len(hits) > 2:
                break
    return hits


found = 0
for pos in range(0, len(g) - 4, 4):
    if g[pos] != 0x10:
        continue
    r = lz77(g, pos)
    if not r:
        continue
    buf, clen = r
    for w in words:
        for step in (1, 2):
            h = rel(buf, w, step)
            if h:
                found += 1
                print(f"block {pos:#08x} (comp {clen:#x} -> {len(buf):#x}): {w!r} step {step} at {h}")
print("done", found)
