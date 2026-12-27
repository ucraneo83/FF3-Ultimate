#!/usr/bin/env python3
"""The "ULTIMATE" ribbon under the title logo: our own drawing, shared by the
Ultimate projects (no game graphics in it). The letters are in
tools/title_ribbon.txt (# = white), the rest is drawn here.

176 x 24 pixels: black at the ends and dark red in the middle, with a gold edge (the
logo has flames in it), ULTIMATE in white with a shadow.

Writes (untracked, like the other built graphics):
  assets/gfx/title_ribbon.4bpp  96 tiles for sprite vram $6100 (tiles $010-$06f):
                                16x16 sprites, 8 to a row: 11 for lines 0-15, then
                                11 for lines 16-23 (their lower half is empty)
  assets/gfx/title_ribbon.pal   16 colours (1 white, 2 black, 3 gold, 4-15 black to
                                red) in 32 steps of light, from black

Usage: python3 -I tools/gen_title_ribbon.py
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H, COLS = 176, 24, 11
GAP, TOP = 7, 5                         # between letters; the letters' first line
RED, GOLD = (140, 16, 10), (236, 174, 90)
STEPS = 12                              # colours 4-15
BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))


def letters():
    out = {}
    for part in open(os.path.join(ROOT, "tools", "title_ribbon.txt")).read().split("\n\n"):
        rows = part.strip("\n").split("\n")
        if len(rows) > 1:
            out[rows[0]] = rows[1:]
    return out


def main():
    pix = [[0] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            if y in (0, H - 1) or x in (0, W - 1):
                pix[y][x] = 3
                continue
            d = min(x, W - 1 - x) / (W / 2 - 1)         # 0 at the ends, 1 in the middle
            v = d * (STEPS - 1)
            m = min(x, W - 1 - x)                       # the dither mirrors too
            v = int(v) + (v - int(v) > (BAYER[y % 4][m % 4] + 0.5) / 16)
            pix[y][x] = 4 + min(v, STEPS - 1)
    font = letters()
    x = (W - sum(len(font[c][0]) for c in "ULTIMATE") - 7 * GAP) // 2
    dots = set()
    for c in "ULTIMATE":
        assert len(font[c]) == 13 and len({len(r) for r in font[c]}) == 1, c
        for r, row in enumerate(font[c]):
            dots |= {(x + i, TOP + r) for i, p in enumerate(row) if p == "#"}
        x += len(font[c][0]) + GAP
    for x, y in dots:
        pix[y + 1][x + 1] = 2
    for x, y in dots:
        pix[y][x] = 1
    tiles = bytearray(96 * 32)
    for n in range(2 * COLS):
        ox, oy = n % COLS * 16, n // COLS * 16
        for r in range(16):
            for c in range(16):
                v = pix[oy + r][ox + c] if oy + r < H else 0
                t = (n // 8 * 32 + n % 8 * 2 + r // 8 * 16 + c // 8) * 32 + r % 8 * 2
                for p in range(4):
                    if v >> p & 1:
                        tiles[t + (p & 1) + (p >> 1) * 16] |= 0x80 >> c % 8
    pal = [(0, 0, 0), (255, 255, 255), (0, 0, 0), GOLD]
    pal += [tuple(c * i / (STEPS - 1) for c in RED) for i in range(STEPS)]
    words = [sum(max(0, round(c * 31 / 255) - 31 + light) << 5 * i for i, c in enumerate(rgb))
             for light in range(32) for rgb in pal]
    gfx = os.path.join(ROOT, "assets", "gfx")
    open(os.path.join(gfx, "title_ribbon.4bpp"), "wb").write(tiles)
    open(os.path.join(gfx, "title_ribbon.pal"), "wb").write(b"".join(w.to_bytes(2, "little") for w in words))
    print("title ribbon:", len(tiles), "bytes")


if __name__ == "__main__":
    main()
