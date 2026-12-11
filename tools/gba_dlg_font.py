#!/usr/bin/env python3
"""GBA dialogue font for the SNES large font: data from the user's own FF6 Advance ROM.

Writes (untracked, never commit: copyrighted data), for the SNES dialogue codes $20-$7F:
  assets/data/vwf/dlg_body.bin    96 x 12 rows, 16-bit words (the letter's first column at
                                  bit 11, as LargeFontGfx), the glyph body (field dialogue)
  assets/data/vwf/dlg_large.bin   96 x 11 rows: the same in the LargeFontGfx format (22
                                  bytes; the 12-row element icons lose their last row)
  assets/data/vwf/dlg_shadow.bin  96 x 12 rows, same format: the GBA's own shadow
                                  (right, below, diagonal, hand-tuned on a few glyphs)
  assets/data/vwf/dlg_width.bin   96 widths (pixels, as the GBA advances the pen)
  assets/data/vwf/small_font.bin  the SNES 8x8 font with the GBA menu font glyphs
                                  (needs menu_font.bin from tools/gba_menu_font.py)

GBA dialogue font ("FONT" at 0x162CD0): u16 ASCII->glyph map at +8, u32 glyph offsets at
+0x108; a glyph record starts at FONT + offset - 4: width, bytes per row, then 12 rows,
2 bits per pixel, leftmost pixel in the low bits (1 = body, 2 = shadow). GBA row r goes to
SNES row r.

Usage: python3 -I tools/gba_dlg_font.py <ff6 advance rom>
"""
import json
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

FONT = 0x162CD0
OUT = os.path.join(ROOT, "assets", "data", "vwf")
# SNES dialogue codes without an ASCII glyph in the GBA font: GBA glyph index (or a
# character whose glyph is used); "..." is three periods, as the GBA writes it
SPECIAL = {
    0x62: '"', 0x63: "'", 0x67: "...", 0x71: 110, 0x73: '"',
    0x76: 102, 0x77: "x", 0x78: 103, 0x79: 104, 0x7A: 105, 0x7B: 106, 0x7C: 107,
    0x7D: 108, 0x7E: 109, 0x7F: " ",
}


def load(g):
    assert g[FONT:FONT + 4] == b"FONT"
    cmap = struct.unpack_from("<127H", g, FONT + 8)

    def glyph(i):
        o = FONT + struct.unpack_from("<I", g, FONT + 0x108 + 4 * i)[0] - 4
        w, bpr = g[o], g[o + 1]
        rows = [[(b >> s) & 3 for b in g[o + 2 + r * bpr:o + 2 + (r + 1) * bpr] for s in (0, 2, 4, 6)]
                for r in range(12)]
        return w, rows

    def char(ch):
        i = cmap[ord(ch)]
        assert i != 0xFFFF, ch
        return glyph(i)
    return glyph, char


def compose(parts):
    """Glyphs side by side (each at its width): (width, rows)."""
    x, rows = 0, [[0] * 24 for _ in range(12)]
    for w, px in parts:
        for r in range(12):
            for c, v in enumerate(px[r]):
                if v and x + c < 24 and not rows[r][x + c] == 1:
                    rows[r][x + c] = v
        x += w
    return x, rows


def words(rows, value, n):
    out = bytearray()
    for r in range(n):
        wd = 0
        for c, v in enumerate(rows[r]):
            if v == value:
                assert c <= 11, "glyph wider than the SNES cell"
                wd |= 1 << (11 - c)
        out += struct.pack("<H", wd)
    return out


def main():
    g = open(sys.argv[1], "rb").read()
    glyph, char = load(g)
    tbl = json.load(open(os.path.join(HERE, "char_table", "dialog_en.json")))
    code_char = {}
    for k, v in tbl.items():
        c = int(k, 16)
        if 0x20 <= c < 0x80:
            code_char[c] = v if isinstance(v, str) else v[0]
    body, large, shadow, width = bytearray(), bytearray(), bytearray(), bytearray()
    for code in range(0x20, 0x80):
        src = SPECIAL.get(code, code_char.get(code))
        if isinstance(src, int):
            w, rows = glyph(src)
        elif src == "...":
            w, rows = compose([char(".")] * 3)
        elif src is None or src == " ":
            w, rows = char(" ") if src == " " else (0, [[0] * 12 for _ in range(12)])
        else:
            assert len(src) == 1 and ord(src) < 127, (hex(code), src)
            w, rows = char(src)
        body += words(rows, 1, 12)
        large += words(rows, 1, 11)
        shadow += words(rows, 2, 12)
        width.append(w)
    os.makedirs(OUT, exist_ok=True)
    files = (("dlg_body.bin", body), ("dlg_large.bin", large), ("dlg_shadow.bin", shadow),
             ("dlg_width.bin", width))
    for name, data in files:
        open(os.path.join(OUT, name), "wb").write(data)
    print(OUT + ": " + ", ".join(f"{n} {len(d)}" for n, d in files))
    small_font()


def small_font():
    """assets/data/vwf/small_font.bin: the SNES 8x8 font (battle menus, field timer, any
    menu letter the VWF doesn't draw) with the GBA menu font glyphs of codes $80-$fe,
    centered in the cell as menu/vwf.asm VwfPatchFont does (menu_font.bin: per code a
    width byte and 8 rows x 2 planes, left-aligned, SNES colours)."""
    menu = open(os.path.join(OUT, "menu_font.bin"), "rb").read()
    font = bytearray(open(os.path.join(ROOT, "assets", "gfx", "small_font.en.2bpp"), "rb").read())
    n = 0
    for code in range(0x80, 0xFF):
        rec = menu[(code - 0x80) * 17:(code - 0x80 + 1) * 17]
        if len(rec) < 17 or rec[0] == 0:
            continue
        sh = (8 - (rec[0] - 1)) // 2
        font[code * 16:code * 16 + 16] = bytes(b >> sh for b in rec[1:17])
        n += 1
    for code, gl in BUTTON_GLYPHS.items():   # the round A/B buttons of the prompts
        font[code * 16:code * 16 + 16] = button_glyph(gl)
    open(os.path.join(OUT, "small_font.bin"), "wb").write(font)
    print(f"{OUT}/small_font.bin: {n} GBA glyphs, A/B buttons at $d0/$d1")


# GBA menu font glyphs (by index, no ASCII code) of the round A and B buttons
# ("(A) Confirm", "(B) Back"): SNES small font codes $d0, $d1 (blank in the
# English font), char table small_symbols_en {btn_a}, {btn_b}
BUTTON_GLYPHS = {0xD0: 0x62, 0xD1: 0x63}
MENU_FONT = 0x161FF4


def button_glyph(index):
    """8x8 SNES 2bpp tile of a GBA menu font glyph (white body colour 3, black
    colour 1), centered across the cell."""
    g = open(sys.argv[1], "rb").read()
    n = struct.unpack_from("<H", g, MENU_FONT + 6)[0]
    o = MENU_FONT + struct.unpack_from(f"<{n}I", g, MENU_FONT + 0x108)[index] - 4
    width, bpr = g[o], g[o + 1]
    sh = max(0, (8 - width) // 2)
    out = bytearray()
    rows = [g[o + 2 + r * bpr:o + 2 + (r + 1) * bpr] for r in range(8)]
    for row in rows:                             # all 8 rows (the button fills the cell)
        px = [(b >> s) & 3 for b in row for s in (0, 2, 4, 6)][:8]
        p0 = p1 = 0
        for x, v in enumerate(px):
            c = {0: 0, 1: 3, 2: 1, 3: 3}[v]
            if 0 <= x + sh < 8:
                p0 |= (c & 1) << (7 - x - sh)
                p1 |= (c >> 1) << (7 - x - sh)
        out += bytes((p0, p1))
    return bytes(out)


if __name__ == "__main__":
    main()
