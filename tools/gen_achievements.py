#!/usr/bin/env python3
"""Achievements screen data (Steam 2015 list, 28; menu/achieve.asm).

Reads (untracked):
  assets/achievements/achievements.txt   27 lines "name|description"
  assets/achievements/NN.png             optional badge per achievement
                                         (01-27; else a placeholder icon)
Writes (untracked):
  assets/data/achieve/achieve_text.inc   names and two description lines,
                                         SNES menu font codes, fixed size
  assets/data/achieve/achieve_icons.4bpp 27 icons, 24x24 = 9 tiles each
                                         (rows of 3 tiles, top to bottom)
  assets/data/achieve/achieve_pal.bin    27 x (colour palette, grey palette),
                                         16 BGR555 colours each

Needs assets/data/vwf/menu_font.bin (tools/gba_menu_font.py) for the widths.
Usage: python3 -I tools/gen_achievements.py
"""
import colorsys
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from gba_menu_font import snes_charmap  # noqa: E402

COUNT = 27                               # the Steam list less Customer Appreciation
NAME_SIZE = 32
DESC_SIZE = 64
DESC_WIDTH = 208                         # pixels per description line
ICON = 24


def text_width(s, font, cmap):
    w = 0
    for ch in s:
        if ch == " ":
            w += 3
            continue
        code = cmap[ch]
        w += (font[(code - 0x80) * 17] or 4) if code >= 0x80 else 8
    return w


def encode(s, cmap, size):
    missing = [ch for ch in s if ch != " " and ch not in cmap]
    if missing:
        raise SystemExit(f"no menu glyph for {missing} in {s!r}")
    b = [0xFF if ch == " " else cmap[ch] for ch in s]
    if len(b) >= size:
        raise SystemExit(f"too long: {s!r}")
    return b + [0] * (size - len(b))


def wrap(s, font, cmap):
    words, lines, cur = s.split(" "), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if text_width(t, font, cmap) <= DESC_WIDTH:
            cur = t
        else:
            lines.append(cur)
            cur = w
    lines.append(cur)
    if len(lines) > 2:
        raise SystemExit(f"description needs {len(lines)} lines: {s!r}")
    return lines + [""] * (2 - len(lines))


DIGITS = ["111101101101111", "010110010010111", "111001111100111", "111001111001111",
          "101101111001001", "111100111001111", "111100111101111", "111001001010010",
          "111101111101111", "111101111001111"]


def placeholder(n):
    """a coloured medal with the number (until the badges are in)"""
    im = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    r, g, b = colorsys.hsv_to_rgb((n * 0.137) % 1.0, 0.65, 0.95)
    base = (int(r * 255), int(g * 255), int(b * 255), 255)
    dark = tuple(int(c * 0.45) for c in base[:3]) + (255,)
    d.ellipse((1, 1, 22, 22), fill=dark)
    d.ellipse((2, 2, 21, 21), fill=base)
    d.ellipse((5, 5, 18, 18), fill=dark)
    s = str(n + 1)
    x0 = 12 - (len(s) * 4 - 1) // 2
    for k, ch in enumerate(s):
        pat = DIGITS[int(ch)]
        for i, bit in enumerate(pat):
            if bit == "1":
                d.point((x0 + k * 4 + i % 3, 9 + i // 3), fill=(255, 255, 255, 255))
    return im


def to_snes(c):
    return (c[0] >> 3) | ((c[1] >> 3) << 5) | ((c[2] >> 3) << 10)


def icon_data(im):
    im = im.convert("RGBA").resize((ICON, ICON), Image.LANCZOS)
    rgb = Image.new("RGB", im.size)
    rgb.paste(im, mask=im.split()[3])
    q = rgb.quantize(colors=15, method=Image.MEDIANCUT)
    pal = q.getpalette()[:45]
    pal += [0] * (45 - len(pal))
    alpha = im.split()[3].load()
    px = q.load()
    idx = [[0 if alpha[x, y] < 128 else px[x, y] + 1 for x in range(ICON)] for y in range(ICON)]
    cols = [(0, 0, 0)] + [tuple(pal[3 * i:3 * i + 3]) for i in range(15)]
    colour = [to_snes(c) for c in cols]
    grey = []
    for c in cols:
        y = int((0.30 * c[0] + 0.59 * c[1] + 0.11 * c[2]) * 0.55)
        grey.append(to_snes((y, y, y)))
    tiles = bytearray()
    for ty in range(3):
        for tx in range(3):
            planes = [bytearray(8) for _ in range(4)]
            for r in range(8):
                for c in range(8):
                    v = idx[ty * 8 + r][tx * 8 + c]
                    for p in range(4):
                        if v >> p & 1:
                            planes[p][r] |= 0x80 >> c
            for r in range(8):
                tiles += bytes([planes[0][r], planes[1][r]])
            for r in range(8):
                tiles += bytes([planes[2][r], planes[3][r]])
    palb = bytearray()
    for v in colour + grey:
        palb += bytes([v & 0xFF, v >> 8])
    return tiles, palb


def main():
    src = os.path.join(ROOT, "assets", "achievements")
    lines = [l.rstrip("\n") for l in open(os.path.join(src, "achievements.txt"), encoding="utf-8")
             if l.strip()]
    if len(lines) != COUNT:
        raise SystemExit(f"{len(lines)} achievements, need {COUNT}")
    font = open(os.path.join(ROOT, "assets", "data", "vwf", "menu_font.bin"), "rb").read()
    cmap = snes_charmap()
    out = ["; achievements (tools/gen_achievements.py): never commit", "",
           f"ACH_COUNT = {COUNT}", f"ACH_NAME_SIZE = {NAME_SIZE}",
           f"ACH_DESC_SIZE = {DESC_SIZE}", "", "AchNameTbl:"]
    descs = []
    for l in lines:
        name, desc = l.split("|")
        out.append("        .byte " + ",".join(f"${x:02x}" for x in encode(name, cmap, NAME_SIZE))
                   + f"  ; {name}")
        descs.append(wrap(desc, font, cmap))
    out += ["", "AchDescTbl:"]
    for d1, d2 in descs:
        for d in (d1, d2):
            out.append("        .byte " + ",".join(f"${x:02x}" for x in encode(d, cmap, DESC_SIZE))
                       + f"  ; {d}")
    dst = os.path.join(ROOT, "assets", "data", "achieve")
    os.makedirs(dst, exist_ok=True)
    with open(os.path.join(dst, "achieve_text.inc"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out) + "\n")
    gfx, pals, badges = bytearray(), bytearray(), 0
    for n in range(COUNT):
        p = os.path.join(src, f"{n + 1:02d}.png")
        if os.path.exists(p):
            im = Image.open(p)
            badges += 1
        else:
            im = placeholder(n)
        t, pl = icon_data(im)
        gfx += t
        pals += pl
    open(os.path.join(dst, "achieve_icons.4bpp"), "wb").write(gfx)
    open(os.path.join(dst, "achieve_pal.bin"), "wb").write(pals)
    print(f"{COUNT} achievements, {badges} badges, {COUNT - badges} placeholders")


if __name__ == "__main__":
    main()
