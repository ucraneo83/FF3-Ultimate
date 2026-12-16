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

from PIL import Image, ImageDraw, ImageEnhance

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


# ---------------------------------------------------------------- icons from the game's art
# each achievement: a red medal (gold for the first) around game art. "map" = a field sprite
# sheet and palette (standing, facing down; "ready" = the battle-ready pose), "mon" = a
# battle sprite (name in assets/gfx/monster_gfx, palette file or advance.pal index).
# Palettes are the ones the game gives these sprites (src/event/npc_prop.asm).
ART = [
    ("map", "terra", "terra"), ("map", "esper_terra", "esper_terra"), ("map", "locke", "locke"),
    ("map", "strago", "strago_relm_gau_gogo"), ("map", "shadow", "cyan_shadow_setzer"),
    ("map", "relm", "strago_relm_gau_gogo"), ("map", "mog", "mog_umaro"), ("map", "umaro", "mog_umaro"),
    ("map", "gogo", "strago_relm_gau_gogo"), ("map", "edgar", "edgar_sabin_celes"),
    ("map", "sabin", "edgar_sabin_celes"), ("map", "cyan", "cyan_shadow_setzer"),
    ("map", "gau", "strago_relm_gau_gogo"), ("map", "setzer", "cyan_shadow_setzer"),
    ("map", "strago", "strago_relm_gau_gogo", "ready"), ("map", "celes", "edgar_sabin_celes"),
    ("map", "cid", "strago_relm_gau_gogo"), ("map", "kefka", "strago_relm_gau_gogo"),
    ("map", "rich_man", "locke"), ("map", "treasure_chest", "vehicle"), ("map", "ramuh", "cyan_shadow_setzer"),
    ("map", "siegfried", "cyan_shadow_setzer"), ("map", "ultros", "mog_umaro"),
    ("mon", "doom_gaze", "doom_gaze", (38, 4, 19)), ("map", "dragon", "terra"),
    ("map", "ghost", "edgar_sabin_celes"), ("mon", "atmaweapon", 22),
]
FRAMES = {"down": (0, 1, 2, 3, 4, 5), "ready": (62, 63, 64, 65, 66, 67)}
GFX = os.path.join(ROOT, "assets", "gfx")


def snes_pal(data, n=16):
    out = []
    for i in range(n):
        v = data[2 * i] | data[2 * i + 1] << 8
        out.append(((v & 31) << 3, (v >> 5 & 31) << 3, (v >> 10 & 31) << 3, 0 if i == 0 else 255))
    return out


def tile_px(data, t):
    b = data[t * 32:t * 32 + 32]
    return [[sum(1 << p for p in range(4) if b[(p // 2) * 16 + r * 2 + (p & 1)] >> (7 - c) & 1)
             for c in range(8)] for r in range(8)]


def map_sprite(sheet, palname, pose="down"):
    d = open(os.path.join(GFX, "map_sprite_gfx", sheet + ".4bpp"), "rb").read()
    pal = snes_pal(open(os.path.join(GFX, "map_sprite_pal", palname + ".pal"), "rb").read())
    im = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    for k, t in enumerate(FRAMES[pose]):
        px = tile_px(d, t)
        for r in range(8):
            for c in range(8):
                im.putpixel(((k % 2) * 8 + c, (k // 2) * 8 + r), pal[px[r][c]])
    return im


def monster_sprite(name, pal):
    d = open(os.path.join(GFX, "monster_gfx", name + ".4bpp"), "rb").read()
    if isinstance(pal, int):        # a palette of the Advance monsters (advance.pal)
        pd = open(os.path.join(GFX, "monster_gfx_ex", "advance.pal"), "rb").read()[pal * 32:pal * 32 + 32]
    else:
        pd = open(os.path.join(GFX, "monster_gfx", pal + ".pal"), "rb").read()
    pal = snes_pal(pd)
    n = 16 if len(d) >= 256 * 32 else 8
    im = Image.new("RGBA", (n * 8, n * 8), (0, 0, 0, 0))
    for t in range(n * n):
        px = tile_px(d, t)
        for r in range(8):
            for c in range(8):
                im.putpixel(((t % n) * 8 + c, (t // n) * 8 + r), pal[px[r][c]])
    return im


def medal(n):
    kind, name, pal, *pose = ART[n]
    art = map_sprite(name, pal, *pose) if kind == "map" else monster_sprite(name, pal)
    if pose and isinstance(pose[0], tuple):     # a big sprite: a square around its head
        x0, y0, side = pose[0]
        art = art.crop((x0, y0, x0 + side, y0 + side))
    art = art.crop(art.getbbox())
    inner = 19
    if kind == "mon":                # battle sprites: scaled to fit the disc
        k = inner / max(art.size)
        art = art.resize((max(1, round(art.width * k)), max(1, round(art.height * k))), Image.LANCZOS)
        # dark sprites turn to mush when shrunk: lift brightness and contrast
        rgb = ImageEnhance.Contrast(ImageEnhance.Brightness(art.convert("RGB")).enhance(1.5)).enhance(1.6)
        rgb.putalpha(art.split()[3].point(lambda v: 255 if v >= 96 else 0))
        art = rgb
    elif art.height > inner:         # field sprites stay pixel for pixel: head and body
        art = art.crop((0, 0, art.width, inner))
    gold = n == 0
    rim = [(64, 40, 8), (200, 150, 40), (250, 220, 120)] if gold else [(64, 8, 8), (176, 32, 32), (240, 128, 96)]
    im = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((0, 0, 23, 23), fill=rim[0] + (255,))
    d.ellipse((1, 1, 22, 22), fill=rim[1] + (255,))
    d.arc((1, 1, 22, 22), 150, 300, fill=rim[2] + (255,))
    light = kind == "mon"
    d.ellipse((3, 3, 20, 20), fill=(96, 104, 150, 255) if light else (52, 60, 104, 255))
    mask = Image.new("L", (ICON, ICON), 0)
    ImageDraw.Draw(mask).ellipse((3, 3, 20, 20), fill=255)
    layer = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    layer.paste(art, ((ICON - art.width) // 2, 3 + max(0, (18 - art.height) // 2)), art)
    clip = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    clip.paste(layer, (0, 0), Image.composite(layer.split()[3], Image.new("L", (ICON, ICON), 0), mask))
    im.alpha_composite(clip)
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
            try:
                im = medal(n)
            except (OSError, ValueError, KeyError) as e:     # art not ripped yet: the numbered medal
                print(f"achievement {n + 1}: no art ({e}), placeholder")
                im = placeholder(n)
        t, pl = icon_data(im)
        gfx += t
        pals += pl
    open(os.path.join(dst, "achieve_icons.4bpp"), "wb").write(gfx)
    open(os.path.join(dst, "achieve_pal.bin"), "wb").write(pals)
    print(f"{COUNT} achievements, {badges} badges (assets/achievements/NN.png), the rest from the game's art")


if __name__ == "__main__":
    main()
