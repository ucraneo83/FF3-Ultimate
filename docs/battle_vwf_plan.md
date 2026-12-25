# Battle menus in the GBA font, drawn proportionally: plan (2026-12-05)

Goal (user): no SNES font survives; battle menus drawn proportionally like the
field menus (`src/menu/vwf.asm`). Status: B1 committed (1e5cc10), B2 committed (25e664e),
B3 done. Before B1 the battle menus showed the GBA menu font's letters,
each centered in an 8x8 cell (`assets/data/vwf/small_font.bin`), so words
looked spaced out.

## B1 as built (`src/ex/btl_vwf_ex.asm`)
- `DrawMenuKana` (every menu letter) calls `BtlVwfLetter_ext`: same writes,
  plus a record of the cell, the letter, what the cell showed and the flags.
- The end of `DrawMenuText` calls `BtlVwfFlush_ext`: the records are cut into
  pieces (letters of one colour in a row with single spaces inside; or digits
  only), each piece of two or more characters is drawn into a run of pool
  tiles (codes $01-$7f, bg3 tiles $101-$17f) and its cells get the run's codes,
  blanks after it. Digit pieces are right-aligned: the last digit where the 8x8
  font draws it, so HP/MP keep their right edge.
- Cache: a tile belongs to the cell it was drawn for; the same piece at the
  same cell reuses its run (checked first through the code the cell showed),
  so redraws send nothing. A tile whose cell shows another code may be taken.
  No room: the piece stays in the 8x8 font.
- RAM: bank $7f $9000-$9e3f (tile copy, owners, runs, records, pieces); no
  battle code uses $7f8000-$7f9fff (checked in the code and by filling bank $7f
  before an Ultros battle).
- Vram: the battle nmi sends the new tiles first (`BtlVwfNmi_ext`, before the
  tilemaps, up to 64 tiles a frame), not while a battle dialogue has the font
  area ($7e64d5 set); `ReloadSmallFontGfx` (dialogue closed) has the whole pool
  sent again. `LoadMenuGfx` (battle start) empties the pool.
- Bank C1 grew 7 bytes ($2e left).
- Checked: commands, character names, HP (and HP after damage), monster names,
  Def., the Ultros battle (messages at the top) and the Whelk battle (its
  dialogue overwrites the font; menus come back right after it closes).

## B2 as built (lists)
- `DrawListKana` (every list letter) calls `BtlVwfListLetter_ext`; the end of
  the list row draw (`@63f4`) flushes. A list piece's tiles belong to its place
  in the row buffer (`$7e5e4d`), not to a screen cell: the nmi copies the
  buffer to one of the list's vram rows, so its tiles stay pending until that
  copy (`w7e7ba9`/`w7e7baa`), then belong to that vram row until it is drawn
  again. Scrolling back reuses the tiles of a row drawn before (same text,
  same place).
- Runs need not be contiguous: a piece's tiles are chained (`BV_LINK`), so the
  pool is used to the last tile.
- A list window hides the command, monster name, name and HP windows: while it
  is open (`menu.asm` @5088/@5098), a list piece that finds too few free tiles
  borrows theirs (saved to $7f8000-$7f8c7f) and the close (@50b6, every list
  closes there) gives them back, the list's tiles freed. Those hidden texts do
  not take tiles while the list is open: they wait (`BV_DEFER`), like any text
  that finds no room, and are drawn at the next flush with no list open.
- Main thread and nmi both draw menu text (the main thread draws whole list
  pages): main thread letters have their own records (`BV_RECM`), and its
  flush holds the battle nmi off (`zNMIState`, the nmi's own guard) so the two
  never share the pool state. A long page costs a few lag frames at most.
- RAM: bank $7f $8000-$8fff (lent tiles, deferred and main thread records) and
  $9000-$9fff.
- Checked: items (scrolling down and back), magic, lore, rage, dance, magitek,
  throw, equip (hand swap and back), close and reopen; commands, names and HP
  come back right after each list.

## B3 (checks) so far
- Not drawn proportionally: the mp texts (`w7e5ca5`, cells $5ca5-$5d14). The
  nmi copies them to bg1 as font code + $54 (`interrupt.asm` @0525), so pool
  codes there showed blocks in the current/max mp box.
- List letters $00-$7f are drawn as the blank $ff: some texts keep kana that
  the English font draws blank (the summon window's "MP": $2c, $2f), and
  those codes are pool tiles.
- Checked: tools list, tools in the item list, Bushido gauge, esper window
  (harness `build/p8/b3a.sh`-`b3c.sh`, compared with the Dec 2 ROM), then
  Gogo (Mimic), Umaro (no menu), Trance/Revert and the trance gauge, a
  Colosseum battle (`BTL=023F`, `b3e.sh`) and Condemned (`b3f.sh`, same as
  the Dec 2 ROM): all fine. B3 done.

## B4 (full GBA names) as built
- A letter piece that is a name shortened for the SNES fields is drawn with
  the full GBA name (`BtlVwfLong`) when the full name fits in the piece's
  cells and the blank cells after it (same row, same colour, up to the next
  text or symbol), a pixel to spare, as the field menus do (`VwfLongName`).
- Same table as the field menus (`VwfLong`, `long_names.bin`, now `.global`
  in `menu_main.asm`): fingerprint and compare with the space inside names
  as `$ff`. Item and magic names keep their icon in its 8x8 cell before the
  piece; the table's names include the icon, so it joins the comparison and
  is left out of the drawing and the width (piece +10: the full name, bit 15
  = icon first).
- Checked (`build/p8/gn1.sh`-`gn3.sh`): item list (Thief's Knife,
  Kiku-ichimonji, Fuma Shuriken, Lightning Scroll, Miracle Shoes, Behemoth
  Suit), magic list (Blizzard, Thunder, Blizzara), rage list in two columns
  (Imperial Soldier, Magna Roader, Lesser Lopros, Holy Dragon, Brachiosaur,
  Tyrannosaur), monster window (Great Behemoth, Great Malboro, Silver Lobo,
  Land Grillon), equip window (Paladin's Shield); part 2 lists again,
  regression set, release build.

## Monster counts (Advance)
- `DrawMonsterNames` calls `BtlMonCount_ext` after the names are drawn: the
  count (`w7e2015`, kept by the battle code for every name) goes into cell 9
  of each line (the last inside the window) when it is 2 or more and that
  cell is blank; none in the Chadarnook battle (`$11e0` = `$01c8`), as the
  Japanese version's menu text command `$0c`. Names drawn proportionally
  leave that cell free; the count changing redraws the names
  (`UpdateMonsterNames` compares names and counts). Tests `build/p8/mc1.sh`,
  `mc2.sh`.
- The def. window's "Def." is drawn as Advance's "Defend" through the
  full-name table (`RAW_LONG_PAIRS` in `tools/gba_text_import.py`): it fits
  the same 4 cells proportionally (`build/p8/rd1.sh`; Advance capture
  `grd.sh`).
- The attack name window (large font, `btlgfx/menu.asm`: attack, esper,
  spell and item names, also dialog text command `$0e`) reads the name from
  `BTL_BIG_NAME` ($7f9db4): `BtlBigAtk_ext` / `BtlBigGenju_ext` /
  `BtlBigMagic_ext` / `BtlBigItem_ext` (`ex/btl_vwf_ex.asm`) copy the name
  there, replaced by the full name when `VwfLong` has one (same key and
  fingerprint as the field menus; the icon is part of the key, not drawn).
  The window fits "Lightning Scroll" (16 letters) with room to spare; the
  longest full names are 17. Tests `build/p8/bn1.sh` (spell), `bn4.sh`
  (tool), `bn5.sh` (dance), `bn6.sh` (blitz), `bn7.sh` (summon), `bn8.sh`
  (throw).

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
  the full name is drawn where it fits (B4).
