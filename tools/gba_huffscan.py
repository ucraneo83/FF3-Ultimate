"""Scan the GBA ROM for BIOS Huffman blocks ($24 / $28 headers) and relative-search inside.

Usage: python3 -I gba_huffscan.py <gba> <word>...
"""
import struct
import sys

g = open(sys.argv[1], "rb").read()
words = sys.argv[2:]


def huff(src, pos):
    hdr = struct.unpack_from("<I", src, pos)[0]
    bits = hdr & 15
    if (hdr >> 4) & 15 != 2 or bits not in (4, 8):
        return None
    size = hdr >> 8
    if size < 0x100 or size > 0x200000:
        return None
    tsize = src[pos + 4]
    tree = pos + 5
    data = pos + 4 + (tsize + 1) * 2
    if data & 3:
        return None
    out = bytearray()
    node = tree
    half = 0
    nib = 0
    p = data
    try:
        while len(out) < size:
            word = struct.unpack_from("<I", src, p)[0]
            p += 4
            for b in range(32):
                bit = (word >> (31 - b)) & 1
                n = src[node]
                off = n & 0x3F
                nxt = (node & ~1) + off * 2 + 2
                if nxt >= data:
                    return None
                is_leaf = n & (0x40 if bit else 0x80)
                if bit:
                    nxt += 1
                if is_leaf:
                    v = src[nxt]
                    if bits == 8:
                        out.append(v)
                    else:
                        if half:
                            out.append(nib | (v & 15) << 4)
                        else:
                            nib = v & 15
                        half ^= 1
                    node = tree
                    if len(out) >= size:
                        break
                else:
                    node = nxt
    except (IndexError, struct.error):
        return None
    return bytes(out)


def rel(buf, w, step):
    d = [ord(b) - ord(a) for a, b in zip(w, w[1:])]
    codes = buf if step == 1 else [buf[i] | buf[i + 1] << 8 for i in range(0, len(buf) - 1, 2)]
    for i in range(len(codes) - len(d)):
        if all(codes[i + k + 1] - codes[i + k] == v for k, v in enumerate(d)):
            return i * step, codes[i] - ord(w[0])
    return None


n = 0
for pos in range(0, len(g) - 8, 4):
    if g[pos] not in (0x24, 0x28):
        continue
    buf = huff(g, pos)
    if not buf:
        continue
    n += 1
    hits = [(w, s, rel(buf, w, s)) for w in words for s in (1, 2)]
    hits = [h for h in hits if h[2]]
    print(f"huff {pos:#08x} -> {len(buf):#x}" + (f" HITS {hits}" if hits else ""))
print("blocks", n)
