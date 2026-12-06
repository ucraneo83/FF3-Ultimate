# Dialogue font: audit (2026-12-05)

Question (user): should the opera scene and the chat dialogue use the GBA font?
Status: done (2026-12-05, the user's decision: every SNES font goes). Field
dialogue and battle text use the GBA dialogue font with the GBA shadow
(option 2b, `src/ex/dlg_font_ex.asm`), the 8x8 font has the GBA menu font's
letters; left: battle menus drawn proportionally, the ending font. Below: the
audit as written before the work.

## The two fonts

| | SNES big font | GBA dialogue font |
|---|---|---|
| Where | `LargeFontGfx` C4/90C0, widths `FontWidth` C4/8FC0 | "FONT" block at 0x162CD0 (0x161FF4 is the menu font) |
| Format | 1bpp, 11 rows x 16 px per letter, letter starts at column 4 | 2bpp: 1 = body, 2 = shadow; 12 rows; 1-3 bytes per row |
| Shadow | made by the renderer (`LoadLetterGfx`): body shifted 1 px right and 1 row down | stored in the glyph: right, below and diagonal |
| Size | capitals 8 rows, descenders to row 10; strokes 2 px | capitals 9 rows (rows 1-9), descenders to row 10; strokes 1 px |
| Widths (a e m w A M W space) | 8 8 12 12 8 10 12 5 | 6 6 7 8 7 9 9 3 |
| Used by | field dialogue, battle messages/dialogue (`btlgfx/menu.asm`), ending (`FontWidth` only) | field dialogue (GBA script bank 0x174454 decodes with this font's map) |

The GBA glyph body (rows 1-10) plus a 1-row shadow fits the SNES 11-row letter
cell and the 16 px line pitch: no window or line-spacing change is needed.

## What the font changes in the imported script

Measured over the whole GBA dialogue bank and the current merged SNES text
(`build/p8/fnt3.py`):

- GBA lines as the GBA breaks them: 11,630. They fit the SNES window (220 px) in
  the **SNES font: 8,693** (2,937 too wide, re-wrapped by the importer); in the
  **GBA font: 11,616** (14 too wide).
- Current script: 16,909 window lines in the SNES font, 15,300 in the GBA font
  (-10%: fewer pages and keypresses).
- Pages over 4 lines (the engine's own page break mid-sentence): 1 in the SNES
  font (1861, a status tutorial page), 0 in the GBA font.

So with the GBA font the script keeps the GBA's own line breaks almost
everywhere, the opera and prologue centering matches the GBA's, and the
re-wrap/re-cut code (`dlg_center`, `timed_cuts`, the balanced splits) is rarely
needed. Comparison sample: `build/p8/out/font_cmp.png` (SNES then GBA, same
text, same 220 px window).

## How it could be done

1. **Font data** (tool like `gba_menu_font.py`, from the user's GBA ROM at build,
   untracked): GBA glyphs for SNES dialogue codes $20-$7F, body as 1bpp rows
   (row 1 of the GBA glyph -> row 0 of the SNES cell, column 0 -> column 4) and
   a width table. Symbols with no GBA ASCII glyph (note, ellipsis, quotes and the
   other SNES-only symbols) need the GBA glyph found by code, else keep the SNES
   glyph.
2. **Shadow**, two ways:
   - a. Keep the SNES renderer shadow (diagonal only). Data-only change, but the
     thin 1 px GBA strokes get a thinner shadow than on the GBA.
   - b. Store the GBA shadow as a second 1bpp plane (44 bytes per letter) and
     have `LoadLetterGfx` load it instead of shifting the body (3 shift paths x
     11 rows). Looks like the GBA. Recommended.
3. **Widths everywhere**: `snes_text_width.py` reads the new table, so the
   importer's wrap, centering and page cuts follow on the next import; the field
   engine's word wrap and the DTE pair widths use `FontWidth` at run time.
4. **Battle and ending share the font.** Either switch them too (battle
   messages in the GBA font, if the GBA battle uses it: to be checked in the GBA
   code) or give field dialogue its own font and width table and leave battle and
   ending as they are. The ending credits are out of scope.
5. **Test**: the full regression, the opera (timed pages re-cut), the prologue,
   choices (`DLG_SNES_LAYOUT` entries are measured in SNES widths and need a
   re-check), names/items in text (`VAR_WIDTH` estimates), battle text.

## Recommendation

Yes, port it: it is GBA-only presentation the script was written for, and it
removes most of the SNES re-wrapping. Use option 2b (GBA shadow plane). Decide
battle text after checking which font the GBA battle uses. Rough size: one
session for the data tool and renderer, one for the importer re-run and checks,
then a play-test of the opera and an early scene.

## Open questions for the user

1. Field dialogue only, or battle text too (if the GBA battle uses this font)?
2. GBA shadow (2b, recommended) or keep the SNES shadow (2a, data-only)?
