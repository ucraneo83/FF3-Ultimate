# Battle menus in the GBA font, drawn proportionally: plan (2026-12-05)

Goal (user): no SNES font survives; battle menus drawn proportionally like the
field menus (`src/menu/vwf.asm`). Status: plan; nothing built yet. Today the
battle menus show the GBA menu font's letters, each centered in an 8x8 cell
(`assets/data/vwf/small_font.bin`), so words look spaced out.

## How battle menu text works now
- Strings go through `LoadMenuText` (raw text by `MENU_TEXT` id) and
  `DrawMenuText`, which writes one tilemap entry per letter: the letter's code
  as the tile (bg3 tiles $100 + code, the 8x8 font at vram $5800) on the bottom
  row and a blank tile ($ff) on the row above, flags $21 (or a text colour).
- Lists (items, magic, lore, rage, dance, tools, throw, espers, magitek,
  equip) are drawn a row at a time (`Draw*ListText` -> row buffer `w7e5755`
  -> `DrawListText`), like the field menus.
- HP/MP numbers and gauges use fixed tiles; bg1 gets a copy of the digits and
  "MHP/NedMP" (`BG1TextTiles`).
- Messages, monster dialogue and attack names use the large font: done
  (GBA dialogue font with its shadow, `src/ex/dlg_font_ex.asm`).

## Room for proportional text
- Font codes $00-$7f are blank in the English 8x8 font: 128 bg3 tiles
  ($100-$17f, vram $5800-$5bff) free for a tile pool, as the field VWF uses
  the same blank codes.
- On screen at once, roughly: 4 commands (~16 tiles), 4 names (~16), monster
  names (~20), a list window (~8 rows x 2 columns, ~60). Tight but within 128;
  lists need tile reuse as rows scroll.

## Phases
- **B1 static strings:** command window, character names, monster names,
  row/def, the command-name windows of sub-menus. A string is drawn in the GBA
  menu font into pool tiles (cached by text and cell, so redraws send nothing);
  digits stay on the 8x8 grid (as the field VWF keeps them) so HP/MP don't
  change. Tiles go to vram through a queue the battle NMI sends.
- **B2 lists:** list rows draw into pool tiles, freed when their row is
  redrawn with other text; the two-column magic list keeps its columns.
- **B3 checks:** captures of every battle menu and list, scrolling, text
  colours (disabled grey, selected yellow), morph/condemned, Gogo/Umaro
  menus, Colosseum, the regression set and the battle comparison set.

## Risks
- Battle NMI time: the tile queue must fit beside the existing transfers.
- Text colour is in the tilemap flags; the pool tiles are colour-free, so this
  stays as now.
- Long GBA names are shortened for battle fields (`gba_short_names.py`);
  proportional text could fit more, which is a later choice.
