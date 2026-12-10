#!/usr/bin/env python3
"""Sprite graphics of the title screen's menu (FF6 Advance's title: New Game,
Load Game and Extra under the logo).

Writes (untracked: drawn in the GBA menu font from the user's ROM):
  assets/gfx/title_menu.4bpp   4096 bytes for sprite vram $7800 (tiles $180-$1ff),
                               rows of 16 tiles:
                                 rows 0/2/4  "New Game", "Load Game", "Extra"
                                             (tiles 8-15 of rows 0/2: "Bestiary",
                                             "Music Player")
                                             (8 pixels tall, tiles 0-7: 64 pixels;
                                             the row below stays blank so each
                                             label is four 16x16 sprites)
                                 rows 6-7    the menu's hand cursor (16x16, tiles
                                             0-1), "PRESS ANY BUTTON" (tiles 2-15)
  colours: text body 1, shadow 2; the hand keeps its own colours (12-15)

Needs assets/data/vwf/menu_font.bin (tools/gba_menu_font.py).
Usage: python3 -I tools/gen_title_menu.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from gba_menu_font import snes_charmap  # noqa: E402

LABELS = ["New Game", "Load Game", "Extra"]
LABELS_RIGHT = ["Bestiary", "Music Player"]
PRESS = "PRESS ANY BUTTON"            # row 6 beside the hand (tiles $1e2-$1ef)   # the Extra list: tiles 8-15 of rows 0, 2
TILES_PER_ROW = 16


def main():
    font = open(os.path.join(ROOT, "assets", "data", "vwf", "menu_font.bin"), "rb").read()
    hand = open(os.path.join(ROOT, "assets", "gfx", "menu_sprite.4bpp"), "rb").read()
    cmap = snes_charmap()
    # pixel canvas: 128 x 64, colour indices
    W, H = 128, 64
    pix = [[0] * W for _ in range(H)]
    for n, label in enumerate(LABELS + LABELS_RIGHT):
        x0 = 0 if n < len(LABELS) else 64
        x = x0
        y0 = (n if n < len(LABELS) else n - len(LABELS)) * 16
        for ch in label:
            if ch == " ":
                x += 3                   # the GBA menu font's space
                continue
            code = cmap[ch]
            if code < 0x80:
                raise SystemExit(f"no menu font code for {ch!r}")
            g = font[(code - 0x80) * 17:(code - 0x80) * 17 + 17]
            width = g[0] or 4
            for r in range(8):
                p0, p1 = g[1 + 2 * r], g[2 + 2 * r]
                for c in range(8):
                    v = ((p0 >> (7 - c)) & 1) | (((p1 >> (7 - c)) & 1) << 1)
                    if v and x + c < x0 + 64:
                        pix[y0 + r][x + c] = 1 if v == 3 else 2
            x += width
        assert x <= x0 + 64, (label, x)
    # "PRESS ANY BUTTON" (Advance's title before the menu): row 6, x 16-127, centred
    # (tiles $1e2-$1ef, seven 16x16 sprites from x = 16)
    def width_of(text):
        w = 0
        for ch in text:
            if ch == " ":
                w += 3
                continue
            code = cmap[ch]
            w += font[(code - 0x80) * 17] or 4
        return w
    x = 16 + (112 - width_of(PRESS)) // 2
    for ch in PRESS:
        if ch == " ":
            x += 3
            continue
        code = cmap[ch]
        g = font[(code - 0x80) * 17:(code - 0x80) * 17 + 17]
        for r in range(8):
            p0, p1 = g[1 + 2 * r], g[2 + 2 * r]
            for c in range(8):
                v = ((p0 >> (7 - c)) & 1) | (((p1 >> (7 - c)) & 1) << 1)
                if v and x + c < 128:
                    pix[48 + r][x + c] = 1 if v == 3 else 2
        x += g[0] or 4
    assert x <= 128, x
    # the hand: menu_sprite tiles 0, 1 (top) and 16, 17 (bottom)
    for k, t in enumerate((0, 1, 16, 17)):
        tile = hand[t * 32:t * 32 + 32]
        ox, oy = (k % 2) * 8, 48 + (k // 2) * 8
        for r in range(8):
            for c in range(8):
                b = 7 - c
                v = (((tile[2 * r] >> b) & 1) | (((tile[2 * r + 1] >> b) & 1) << 1)
                     | (((tile[16 + 2 * r] >> b) & 1) << 2) | (((tile[17 + 2 * r] >> b) & 1) << 3))
                pix[oy + r][ox + c] = v
    out = bytearray()
    for ty in range(H // 8):
        for tx in range(TILES_PER_ROW):
            planes = [bytearray(8) for _ in range(4)]
            for r in range(8):
                for c in range(8):
                    v = pix[ty * 8 + r][tx * 8 + c]
                    for p in range(4):
                        if v >> p & 1:
                            planes[p][r] |= 0x80 >> c
            tile = bytearray()
            for r in range(8):
                tile += bytes([planes[0][r], planes[1][r]])
            for r in range(8):
                tile += bytes([planes[2][r], planes[3][r]])
            out += tile
    assert len(out) == 4096
    path = os.path.join(ROOT, "assets", "gfx", "title_menu.4bpp")
    open(path, "wb").write(out)
    print(path, len(out))


if __name__ == "__main__":
    main()
