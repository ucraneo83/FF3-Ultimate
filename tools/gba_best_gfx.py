#!/usr/bin/env python3
"""Bestiary screens (GBA layout): graphics from the user's own FF6 Advance ROM.

Writes (untracked, never commit: copyrighted data):
  assets/data/vwf/best_gfx.bin  32 SNES 4bpp tiles for bg1 tiles $180-$19f:
      0-7   the three stars of a list row (4 x 2 tiles, stars at x 4/12/20,
            y 7): outline colour 10, fill colour 11/12/13 (left/middle/right)
      8-11  L tab, 12-15 R tab (2 x 2 tiles: tl, tr, bl, br, shadow baked)
      16-21 A button, 22-27 B button (2 x 3 tiles, icon at y 6, shadow baked)
      28-29 the L tab's right column over the stars' left column (top, bottom)
    then the scroll arrow's two frames, 2bpp (up; 2 x 2 tiles each, arrow
    at x 4, y 4; colours 1-3 = bg palette 1 colours 1-3, for bg3 palette 4)
  assets/data/vwf/best_pal.bin  16 colours (bg palette 1), then the star
      colours: orange, yellow, white fill, black, blue outline
  assets/data/vwf/btn_gfx.bin  the L, R, A and B buttons of the other menus
      (menu/button_gba.asm): four 16 x 16 sprites in two rows of 16 tiles'
      halves (tl tr of each, then bl br of each), shadow baked, colours 1-10
  assets/data/vwf/btn_pad.bin  control pad, its arrow (3 frames right, 3 up), SELECT
  assets/data/vwf/btn_pal.bin  their 10 colours (sprite palette 7, 1-10)
  assets/data/vwf/best_big.bin  dialogue font for menu codes $80-$ff: per code
      width, 12 body rows, 12 shadow rows (16-bit, bit 15 = leftmost pixel)

GBA sources: obj graphics LZ77 at 0x4E9970 (8-byte header, obj tiles 0-$41),
stars LZ77 at 0x4E9DA8 (header, tiles $42-$51: white, yellow, orange, blue
outline), obj palettes 0 at 0x1C31BC and 1 at 0x4E9E78, dialogue font
(gba_dlg_font.py).

Usage: python3 -I tools/gba_best_gfx.py <ff6 advance rom>
"""
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from gba_dlg_font import load as load_dlg  # noqa: E402
from gba_menu_font import snes_charmap  # noqa: E402

OBJ_LZ = 0x4E9970
STAR_LZ = 0x4E9DA8
PAL0 = 0x1C31BC
PAL1 = 0x4E9E78
GREY = {1: 1, 2: 2, 6: 3, 3: 4, 4: 5, 5: 6, 9: 7, 10: 8, 11: 9}   # gba pal 0 -> snes
SHADOW = 15


def lz77(src, pos):
    assert src[pos] == 0x10
    size = src[pos + 1] | src[pos + 2] << 8 | src[pos + 3] << 16
    out = bytearray()
    p = pos + 4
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
                for _ in range(n):
                    out.append(out[-disp])
            else:
                out.append(src[p])
                p += 1
    return bytes(out)


def gba_tile(data, n):
    b = data[8 + n * 32:8 + n * 32 + 32]
    return [[(b[y * 4 + x // 2] >> (4 * (x & 1))) & 15 for x in range(8)] for y in range(8)]


def sprite(data, n, w, h):
    """w x h pixels of a 1D-mapped sprite starting at tile n."""
    px = [[0] * w for _ in range(h)]
    for ty in range(h // 8):
        for tx in range(w // 8):
            t = gba_tile(data, n + ty * (w // 8) + tx)
            for y in range(8):
                for x in range(8):
                    px[ty * 8 + y][tx * 8 + x] = t[y][x]
    return px


def paste(canvas, px, ox, oy, colour):
    for y, row in enumerate(px):
        for x, v in enumerate(row):
            c = colour(v)
            if c and 0 <= oy + y < len(canvas) and 0 <= ox + x < len(canvas[0]):
                canvas[oy + y][ox + x] = c


def snes_tiles(canvas):
    out = bytearray()
    for ty in range(len(canvas) // 8):
        for tx in range(len(canvas[0]) // 8):
            lo, hi = bytearray(), bytearray()
            for y in range(8):
                p = [0, 0, 0, 0]
                for x in range(8):
                    c = canvas[ty * 8 + y][tx * 8 + x]
                    for b in range(4):
                        p[b] |= ((c >> b) & 1) << (7 - x)
                lo += bytes([p[0], p[1]])
                hi += bytes([p[2], p[3]])
            out += lo + hi
    return out


def blank(w, h):
    return [[0] * w for _ in range(h)]


def main():
    g = open(sys.argv[1], "rb").read()
    obj = lz77(g, OBJ_LZ)
    stars = lz77(g, STAR_LZ)
    gfx = bytearray()

    # stars: orange variant (third 16x16 sprite of the star block)
    star = sprite(stars, 8, 16, 16)
    sc = blank(32, 16)
    for k in (2, 1, 0):                 # the left star is in front
        paste(sc, star, 4 + 8 * k, 7, lambda v, k=k: {5: 10, 3: 11 + k}.get(v, 0) if v else 0)
    gfx += snes_tiles(sc)

    def grey(v):
        if not v:
            return 0
        assert v in GREY, v
        return GREY[v]

    tabs = []
    for icon, shadow, h, oy in ((0x0C, 0x1C, 16, 0), (0x10, 0x1C, 16, 0), (0x04, 0x18, 24, 6), (0x08, 0x18, 24, 6)):
        c = blank(16, h)
        paste(c, sprite(obj, shadow, 16, 16), 1, oy + 1, lambda v: SHADOW if v else 0)
        paste(c, sprite(obj, icon, 16, 16), 0, oy, grey)
        tabs.append(c)
        gfx += snes_tiles(c)
    # L, R, A, B as 16 x 16 sprites; the shadow is colour 10 (black)
    btn = bytearray()
    for pair in ((0x0C, 0x1C), (0x10, 0x1C)), ((0x04, 0x18), (0x08, 0x18)):
        c = blank(32, 16)
        for k, (icon, shadow) in enumerate(pair):
            paste(c, [r[:15] for r in sprite(obj, shadow, 16, 16)[:15]], 16 * k + 1, 1, lambda v: 10 if v else 0)
            paste(c, sprite(obj, icon, 16, 16), 16 * k, 0, grey)
        btn += snes_tiles(c)
    # the control pad (4 tiles); its arrow, 3 frames, as in the GBA (right) and
    # turned (up); SELECT (5 tiles)
    def dark(v):
        return 10 if v and v not in GREY else grey(v)

    c = blank(16, 16)
    paste(c, [r[:15] for r in sprite(obj, 0x14, 16, 16)[:15]], 1, 1, lambda v: 10 if v else 0)
    paste(c, sprite(obj, 0x00, 16, 16), 0, 0, grey)
    pad = bytearray(snes_tiles(c))
    arrows = [sprite(obj, n, 8, 8) for n in (0x2D, 0x2E, 0x3C)]
    for turn in (0, 1):
        for a in arrows:
            if turn:
                a = [[a[x][7 - y] for x in range(8)] for y in range(8)]
            pad += snes_tiles([[dark(v) for v in r] for r in a])
    for n in range(0x32, 0x37):
        pad += snes_tiles([[dark(v) for v in r] for r in sprite(obj, n, 8, 8)])
    # L tab right column in front of the stars' left column
    c = blank(8, 16)
    for y in range(16):
        for x in range(8):
            c[y][x] = tabs[0][y][8 + x] or sc[y][x]
    gfx += snes_tiles(c)
    # tile 30: solid black (the screen edges, window 1 is off here)
    gfx += snes_tiles([[SHADOW] * 8 for _ in range(8)])
    gfx += bytes(32 * 32 - len(gfx))
    # the two arrow frames: obj $25 (16 frames), obj $26 (8 frames); its
    # dark grey (colour 5, two pixels) has no slot in a 2bpp palette: black
    for n, cmap in ((0x25, {1: 1, 2: 2, 6: 3}), (0x26, {1: 1, 5: 3, 6: 3})):
        c = blank(16, 16)
        paste(c, sprite(obj, n, 8, 8), 4, 4, lambda v, cmap=cmap: cmap[v] if v else 0)
        for ty in range(2):
            for tx in range(2):
                for y in range(8):
                    p = [0, 0]
                    for x in range(8):
                        v = c[ty * 8 + y][tx * 8 + x]
                        p[0] |= (v & 1) << (7 - x)
                        p[1] |= (v >> 1 & 1) << (7 - x)
                    gfx += bytes(p)

    p0 = struct.unpack_from("<16H", g, PAL0)
    p1 = struct.unpack_from("<16H", g, PAL1)
    pal = [0] * 16
    for gi, si in GREY.items():
        pal[si] = p0[gi]
    pal[10] = p1[5]
    pal[11] = pal[12] = pal[13] = p1[3]
    pal[14] = p1[1]
    pal[SHADOW] = 0
    anim = [p1[3], p1[2], p1[1], p1[5], p1[4]]
    assert p1[1] == 0x7FFF and p1[5] == 0, (p1,)

    # big font, menu codes $80-$ff
    _, char = load_dlg(g)
    cmap = snes_charmap()
    rev = {}
    for k, v in cmap.items():
        if len(k) == 1 and 32 <= ord(k) < 127:
            rev.setdefault(v, k)
    rev[0xFF] = " "
    rev[0xFE] = " "
    big = bytearray()
    missing = []
    for code in range(0x80, 0x100):
        ch = rev.get(code)
        body, shad, w = [0] * 12, [0] * 12, 0
        if ch:
            try:
                w, rows = char(ch)
            except AssertionError:
                missing.append(ch)
                rows = None
            if rows:
                assert w <= 16, (ch, w)
                for y in range(12):
                    for x, v in enumerate(rows[y][:16]):
                        if v == 1:
                            body[y] |= 0x8000 >> x
                        elif v == 2:
                            shad[y] |= 0x8000 >> x
        big += bytes([w]) + struct.pack("<12H", *body) + struct.pack("<12H", *shad)

    out = os.path.join(ROOT, "assets", "data", "vwf")
    os.makedirs(out, exist_ok=True)
    open(os.path.join(out, "best_gfx.bin"), "wb").write(gfx)
    open(os.path.join(out, "btn_gfx.bin"), "wb").write(btn)
    open(os.path.join(out, "btn_pad.bin"), "wb").write(pad)
    open(os.path.join(out, "btn_pal.bin"), "wb").write(struct.pack("<10H", *pal[1:10], 0))
    open(os.path.join(out, "best_pal.bin"), "wb").write(struct.pack("<16H", *pal) + struct.pack("<5H", *anim))
    open(os.path.join(out, "best_big.bin"), "wb").write(big)
    print("best_gfx.bin", len(gfx), "best_pal.bin", "best_big.bin", len(big),
          "no glyph for", "".join(missing) or "none")


if __name__ == "__main__":
    main()
