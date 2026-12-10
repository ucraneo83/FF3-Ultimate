#!/usr/bin/env python3
"""FF6 Advance's portraits (menus and dialogue) from the user's own GBA ROM.

Advance keeps 23 portraits: a palette table (23 x 16 colours) at GBA 0x5FE55E, then the
graphics at 0x5FE83E, 25 tiles of 4bpp each (800 bytes), in the SNES portrait's own tile
order (field/obj.asm PortraitTiles), only in the GBA's pixel format. Colours are BGR555 as
on the SNES.

Advance's order: 0-13 the playable characters, 14 soldier, 15 imp, 16 Leo, 17 Banon,
18 Terra (esper form), 19 Kefka, 20 ghost, 21 Gestahl, 22 Cid. The SNES has 0-18 (18 is
the ghost), so the port keeps those numbers and adds the four new faces after them:

  assets/gfx/portrait_gba/portrait.4bpp/.pal      19 portraits, SNES numbers 0-18
  assets/gfx/portrait_gba/portrait_ex.4bpp/.pal   19 Terra (esper), 20 Kefka,
                                                  21 Gestahl, 22 Cid (dialogue only)

The output is game data from the user's ROM: it is not tracked by git. The build uses it
when present (Makefile: GBA_PORTRAITS), else the SNES portraits.

Usage: python3 -I tools/gba_portraits.py <ff6 advance.gba>
"""
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "gfx", "portrait_gba")

GBA_PAL = 0x5FE55E
GBA_GFX = 0x5FE83E
GBA_COUNT = 23
TILE = 32
PORTRAIT = 25 * TILE

# port number -> Advance number
MAIN = list(range(18)) + [20]          # 0-17 as Advance, 18 = Advance's ghost (20)
EXTRA = [18, 19, 21, 22]               # 19 Terra (esper), 20 Kefka, 21 Gestahl, 22 Cid


def gba_to_snes_tile(t):
    """GBA 4bpp (two pixels a byte, low nibble left) -> SNES 4bpp planar."""
    out = bytearray(32)
    for y in range(8):
        p = [0, 0, 0, 0]
        for x in range(8):
            b = t[y * 4 + x // 2]
            v = (b >> 4) if x & 1 else (b & 15)
            for k in range(4):
                if v >> k & 1:
                    p[k] |= 0x80 >> x
        out[y * 2], out[y * 2 + 1] = p[0], p[1]
        out[16 + y * 2], out[16 + y * 2 + 1] = p[2], p[3]
    return bytes(out)


def portrait(g, i):
    src = g[GBA_GFX + i * PORTRAIT:GBA_GFX + (i + 1) * PORTRAIT]
    return b"".join(gba_to_snes_tile(src[k * TILE:(k + 1) * TILE]) for k in range(25))


def palette(g, i):
    return g[GBA_PAL + i * 32:GBA_PAL + (i + 1) * 32]


def main():
    g = open(sys.argv[1], "rb").read()
    # sanity: the palette table is followed by the graphics, colour 0 is transparent
    if any(palette(g, i)[1] & 0x80 for i in range(GBA_COUNT)):
        raise SystemExit("not FF6 Advance (U): the portrait palettes don't match")
    os.makedirs(OUT, exist_ok=True)
    for name, ids in (("portrait", MAIN), ("portrait_ex", EXTRA)):
        open(os.path.join(OUT, name + ".4bpp"), "wb").write(b"".join(portrait(g, i) for i in ids))
        open(os.path.join(OUT, name + ".pal"), "wb").write(b"".join(palette(g, i) for i in ids))
        print(f"{OUT}/{name}: {len(ids)} portraits")


if __name__ == "__main__":
    main()
