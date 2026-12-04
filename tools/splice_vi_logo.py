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

# local tile index (within the logo's own 136-tile VRAM slot) used to fill
# the tilemap rows the JP logo doesn't need; must land in the zero/blank
# tail of the graphics region (96..135 are unused once only JP's 96 real
# tiles are copied in).
BLANK_LOCAL_TILE = 110


def main():
    if not os.path.exists(EN_PATH) or not os.path.exists(JP_PATH):
        print('splice_vi_logo: need both %s and %s (run tools/extract_assets.py '
              'with both ROMs in vanilla/ first) -- skipping' % (EN_PATH, JP_PATH))
        return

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

    # tilemap: JP's real rows, then blank-fill the rest (zero would repoint
    # at tile 0, i.e. a real JP glyph, so it must not just be zeroed)
    word = bytes([BLANK_LOCAL_TILE & 0xff, (BLANK_LOCAL_TILE >> 8) & 0xff])
    pad = word * ((EN_TM_SIZE - JP_TM_SIZE) // 2)
    en[EN_TM_OFF:EN_TM_OFF + EN_TM_SIZE] = jp_tilemap + pad

    # graphics: JP's real tiles, zero-padded tail (genuinely blank, matches
    # the BLANK_LOCAL_TILE index above)
    en[EN_GFX_OFF:EN_GFX_OFF + EN_GFX_SIZE] = jp_gfx + b'\x00' * (EN_GFX_SIZE - JP_GFX_SIZE)

    with open(EN_PATH, 'wb') as f:
        f.write(en)
    print('splice_vi_logo: wrote FINAL FANTASY VI logo into %s' % EN_PATH)


if __name__ == '__main__':
    main()
