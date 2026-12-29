#!/usr/bin/env python3

# Replaces the English title screen's "FINAL FANTASY III" logo with the
# Japanese ROM's "FINAL FANTASY VI" logo (same font/art, just the correct
# roman numeral). The English flames, intro art and copyright line are kept
# as-is. Run after tools/extract_assets.py (needs both the US and JP 1.0
# ROMs in vanilla/); idempotent, safe to re-run.
#
# How it works: title_opening.en.4bpp / .jp.4bpp are flat decompressed
# images of SNES WRAM bank $7f, so file offset == WRAM address. The logo's
# BG1 tilemap and tile graphics sit at fixed offsets in both; the
# transfer-size/VRAM-destination constants that src/cutscene/cutscene_main.asm
# uses for the English logo are left untouched, so only this asset file
# changes. See docs/status.md.

import os

EN_PATH = os.path.join('assets', 'gfx', 'title_opening.en.4bpp')
JP_PATH = os.path.join('assets', 'gfx', 'title_opening.jp.4bpp')

EN_TM_OFF, EN_TM_SIZE = 0x8be0, 0x200
EN_GFX_OFF, EN_GFX_SIZE = 0x8de0, 0x1110
JP_TM_OFF, JP_TM_SIZE = 0x8b60, 0x140
JP_GFX_OFF, JP_GFX_SIZE = 0x8ce0, 0xc00

EN_FILE_SIZE = 44712

# The logo's tile 0 is not transparent: it is the solid dark fill that the
# rest of the title screen's BG1 is made of (a transparent tile shows the white
# layer below). The US logo keeps that fill in tile 0, the JP logo in tile 7,
# so JP tiles 0 and 7 are swapped. The JP logo is 5 rows tall, the US slot 8:
# the JP rows go in rows 1-5 (centred like the US logo), the rest is fill.
JP_FILL_TILE = 7
JP_ROWS = 5
TOP_ROW = 1


def main():
    if not os.path.exists(EN_PATH) or not os.path.exists(JP_PATH):
        text = ('splice_vi_logo: need both %s and %s: put the Japanese 1.0 ROM in '
                'vanilla/ as ff6-jp-1.0.sfc too and run "make rip" again' % (EN_PATH, JP_PATH))
        if os.environ.get('US_LOGO') or not os.path.exists(EN_PATH):
            print(text, '-- skipping')
            return
        raise SystemExit(text + ' (or US_LOGO=1 make rip: the title keeps the US logo, '
                         'the ROM is not the released one)')

    with open(EN_PATH, 'rb') as f:
        en = bytearray(f.read())
    with open(JP_PATH, 'rb') as f:
        jp = f.read()

    if len(en) != EN_FILE_SIZE:
        raise SystemExit('splice_vi_logo: unexpected %s size %d (expected %d)'
                          % (EN_PATH, len(en), EN_FILE_SIZE))

    jp_tilemap = jp[JP_TM_OFF:JP_TM_OFF + JP_TM_SIZE]
    jp_gfx = jp[JP_GFX_OFF:JP_GFX_OFF + JP_GFX_SIZE]
    if len(jp_tilemap) != JP_TM_SIZE or len(jp_gfx) != JP_GFX_SIZE:
        raise SystemExit('splice_vi_logo: %s is too small for the JP logo offsets' % JP_PATH)

    # tilemap: swap tile numbers 0 and 7 (flip bits kept), centre the rows
    def swap(n):
        return {0: JP_FILL_TILE, JP_FILL_TILE: 0}.get(n, n)

    words = []
    for i in range(0, JP_TM_SIZE, 2):
        w = jp_tilemap[i] | jp_tilemap[i + 1] << 8
        words.append((w & ~0x3ff) | swap(w & 0x3ff))
    row = 32
    assert len(words) == JP_ROWS * row
    fill = [0] * row
    rows = [fill] * TOP_ROW + [words[r * row:(r + 1) * row] for r in range(JP_ROWS)]
    rows += [fill] * (EN_TM_SIZE // 2 // row - len(rows))
    tm = bytearray()
    for w in sum(rows, []):
        tm += bytes([w & 0xff, w >> 8])
    en[EN_TM_OFF:EN_TM_OFF + EN_TM_SIZE] = tm

    # graphics: JP's tiles with 0 and 7 swapped, zero-padded tail (unused)
    tiles = [jp_gfx[i:i + 32] for i in range(0, JP_GFX_SIZE, 32)]
    tiles[0], tiles[JP_FILL_TILE] = tiles[JP_FILL_TILE], tiles[0]
    en[EN_GFX_OFF:EN_GFX_OFF + EN_GFX_SIZE] = b''.join(tiles) + b'\x00' * (EN_GFX_SIZE - JP_GFX_SIZE)

    with open(EN_PATH, 'wb') as f:
        f.write(en)
    print('splice_vi_logo: wrote FINAL FANTASY VI logo into %s' % EN_PATH)


if __name__ == '__main__':
    main()
