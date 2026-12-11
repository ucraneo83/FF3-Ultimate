#!/usr/bin/env python3
"""Variable-width menu text trial: data from the user's own FF6 Advance ROM.

Writes (untracked, never commit: copyrighted data):
  assets/data/vwf/menu_font.bin   GBA menu font for SNES menu codes $80-$FF:
                                  per code 1 width byte + 8 rows x (plane 0, plane 1),
                                  left-aligned, SNES colours (body 3, shadow 1),
                                  moved down one row to sit on the SNES baseline.
  assets/data/vwf/item_long.bin   full GBA names of items $100-$10E, SNES menu
                                  encoding, 24 bytes each, $00-terminated.
  assets/data/vwf/btl_digits.bin  GBA battle digits 0-9 (bold, the party HP and
                                  MP box numbers; 8x8 tiles at 0x72E078), SNES
                                  2bpp, body 3, shadow 1; then M, H, P.

GBA menu font ("FONT" at 0x161FF4): u16 ASCII->glyph map at +8, u32 glyph offsets
at +0x108; a glyph record starts at FONT + offset - 4: width, bytes per row, then
8 rows, 2 bits per pixel, leftmost pixel in the low bits (1 = body, 2 = shadow).

Usage: python3 -I tools/gba_menu_font.py <ff6 advance rom>
"""
import json
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import gba_text  # noqa: E402

FONT = 0x161FF4
ITEM_NAME_BASE = 4558          # GBA script bank: item names
NEW_ITEMS = range(0x100, 0x10F)
LONG_SIZE = 24
SNES_COLOUR = {0: 0, 1: 3, 2: 1, 3: 3}
BTL_DIGITS = 0x72E078          # GBA 4bpp tiles: 0-9, M, H, P (1 body, 2 shadow)
BTL_DIGIT_TILES = 13


def btl_digits(g):
    out = bytearray()
    for t in range(BTL_DIGIT_TILES):
        src = g[BTL_DIGITS + t * 32:BTL_DIGITS + t * 32 + 32]
        for y in range(8):
            p0 = p1 = 0
            for x in range(8):
                b = src[y * 4 + x // 2]
                c = SNES_COLOUR[(b >> 4) if x & 1 else (b & 15)]
                p0 |= (c & 1) << (7 - x)
                p1 |= (c >> 1) << (7 - x)
            out += bytes((p0, p1))
    return bytes(out)


def snes_charmap():
    m = json.load(open(os.path.join(HERE, "char_table", "text_en.json")))
    out = {}
    for k, v in m.items():
        for ch in (v if isinstance(v, list) else [v]):
            out.setdefault(ch, int(k, 16))
    return out


def glyph(g, code_map, offs, ch):
    i = code_map[ord(ch)]
    if i == 0xFFFF:
        return None
    o = FONT + offs[i] - 4
    width, bpr = g[o], g[o + 1]
    out = bytearray([width])
    rows = []
    for r in range(8):
        row = g[o + 2 + r * bpr:o + 2 + (r + 1) * bpr]
        px = [(b >> s) & 3 for b in row for s in (0, 2, 4, 6)][:8]
        rows.append(px + [0] * (8 - len(px)))
    rows = [[0] * 8] + rows[:7]            # one row down
    for px in rows:
        p0 = p1 = 0
        for x, v in enumerate(px):
            c = SNES_COLOUR[v]
            p0 |= (c & 1) << (7 - x)
            p1 |= (c >> 1) << (7 - x)
        out += bytes([p0, p1])
    return out


def ellipsis(dot):
    out = bytearray([8])
    for r in range(8):
        p0, p1 = dot[1 + 2 * r], dot[2 + 2 * r]
        p0 &= 0xC0
        p1 &= 0xC0
        out += bytes([p0 | p0 >> 3 | p0 >> 6, p1 | p1 >> 3 | p1 >> 6])
    return out


def main():
    g = open(sys.argv[1], "rb").read()
    assert g[FONT:FONT + 4] == b"FONT"
    n = struct.unpack_from("<H", g, FONT + 6)[0]
    code_map = struct.unpack_from("<127H", g, FONT + 8)
    offs = struct.unpack_from(f"<{n}I", g, FONT + 0x108)
    cmap = snes_charmap()
    cmap[" "] = 0xFF
    rev = {}
    for k, v in cmap.items():   # prefer a plain ASCII alias for each code
        if len(k) == 1 and 32 <= ord(k) < 127:
            rev.setdefault(v, k)
    font = bytearray()
    missing = []
    for code in range(0x80, 0x100):
        ch = rev.get(code, "")
        if code == 0xFF:
            ch = " "
        gl = glyph(g, code_map, offs, ch) if len(ch) == 1 and 32 <= ord(ch) < 127 else None
        if ch == "_":                     # the SNES ellipsis: three GBA periods
            gl = ellipsis(glyph(g, code_map, offs, "."))
        if gl is None:
            gl = bytes(17)
            if ch:
                missing.append(ch)
        font += gl
    out = os.path.join(ROOT, "assets", "data", "vwf")
    os.makedirs(out, exist_ok=True)
    open(os.path.join(out, "menu_font.bin"), "wb").write(font)

    gba_text.load_table(g)
    dec = gba_text.load_table(g)
    ptrs = gba_text.strings(g)
    names = bytearray()
    for item in NEW_ITEMS:
        s = gba_text.decode(g, ptrs[ITEM_NAME_BASE + item], dec)
        enc = bytes(cmap[c] for c in s)
        assert len(enc) < LONG_SIZE, s
        names += enc + bytes(LONG_SIZE - len(enc))
        print(f"  item {item:03X}: {s}")
    open(os.path.join(out, "item_long.bin"), "wb").write(names)
    open(os.path.join(out, "btl_digits.bin"), "wb").write(btl_digits(g))
    print("menu font:", len(font) // 17, "codes; no GBA glyph for", "".join(missing) or "none")


if __name__ == "__main__":
    main()
