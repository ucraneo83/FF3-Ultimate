# FF6 Advance port: status log up to 2026-12-07 (current status: docs/status.md)

Branch `advance`. `main` stays vanilla.

## Done
| Area | What works |
|---|---|
| Base | 4 MB ROM, evade and Vanish/Doom fixes (Sketch was already fixed in v1.1), debug build and test harness |
| Movies | PSX opening and ending through MSU-1 (the opera clip is a trailer, left out on purpose) |
| GBA data tweaks | Advance's changes to items, magic, characters and monsters |
| Items | 16-bit item ids; the 15 new items work in menus, shops, battle (Throw and Jump included), the colosseum and events |
| Monsters | 39 new monsters with stats, AI and graphics (4 new sprites, 35 recoloured SNES ones) |
| Espers | 4 new espers: data, menus, learning, summons |
| Spells | Flood, Gravija, Valor |
| Dragons' Den (P0-P3) | 16 maps, events, dialogue, 69 formations, random battles, 26 chests |
| Original maps (P4) | Den entrance, Leviathan and Gilgamesh scenes, esper rumors, Excalipoor auction |
| P5 | Airship landings at the den and the Soul Shrine island, Leviathan ferry, Colosseum (15 Advance entries, Excalipoor → Gilgamesh), Cactuar (kill counter, Gigantuar), menu lock, Crusader tablet (opens the den landing), Soul Shrine (maps, entrances, battle sets), "the end" → save cleared game data |
| P6: regression | All 415 original maps and the original data tables checked against the 1.1 ROM; two text bugs fixed; new map data equals the GBA's |

## Added after P6 (2026-12-03)
- **Formation prizes:** 11 Soul Shrine formations (`$271`-`$27C` except `$274`)
  give a new item on every win, as Advance does. Without this, 10 of the 15
  new items could not be obtained. 8 come from the den's dragons (and their
  shrine rematch); 3 from random Soul Shrine battles (1/4 per run each).
- **Soul Shrine run:** all 128 battles won in order on the debug ROM with
  monsters auto-killed; all 11 prize battles checked.

## Added during the play-through (2026-12-04)
- **Dash (as Advance, GBA 0x081403C0):** on field maps (not the world map)
  holding B, or the new Config option Auto-Dash (page 1, last row), adds one
  speed step: walk 2 → 3, Sprint Shoes 3 → 4. Events that turn the shoes off
  turn dash off too. All 9 cases tested on the debug ROM.
- **Music Player unlock (as Advance):** Extra on the load screen shows the
  Music Player only when a save file has cleared the game (flag set by "the
  end"); other saves show the Bestiary only. Old saves start with it locked.
- **Config page 2:** Bestiary row moved left of the window colour swatches
  (since 2026-12-07 the GBA list, see below).
- **Bestiary picture frame:** one colour, the header window's blue, on all
  four sides (palette 6; the window gradient is off on that window).
- **Dash changes:** with Auto-Dash on, holding B walks (your choice; on the
  GBA B keeps dashing). Advance's speed caps while an event runs (GBA
  0x081404E0): at most 2 (no dash) in South Figaro basement 1, at most 3
  in the Imperial Camp. 13 cases tested. As on the GBA, the speed is picked
  once per tile, so B takes effect at the next step.

## Menus in the GBA look (2026-12-04)
- **M1 windows:** SNES window design 1 with the GBA's navy colours and the
  top-to-bottom darkening (colour math); no window colour choice.
- **M2 font:** all field menu text (strings, numbers, lists, the bestiary,
  music player and load screen) is drawn proportionally in the GBA menu
  font (`src/menu/vwf.asm`; glyphs extracted from your GBA ROM at build by
  `tools/gba_menu_font.py`). Tested: main menu, items and descriptions,
  skills and magic lists, equip, relic, status, config, shop buy/sell, save,
  party lineup, bestiary, music player, load screen.
- **GBA names everywhere (M3):** items, spells, espers and their attacks,
  skills, commands, monsters and their special attacks, status effects,
  rare items, esper bonuses, character names and map titles come from the
  GBA (`tools/gba_text_import.py`, NAMES lists, imported whole). Names
  longer than the SNES fields are shortened for battle
  (`tools/gba_short_names.py`); the field menus draw the full GBA name where
  it fits (`assets/data/vwf/long_names.bin`, VwfLongName). Dialogue keeps
  the SNES text; saves keep their stored character names.
- **GBA menu labels (M3):** 106 field menu labels use the GBA wording
  (Items, Abilities, Relics, Sort, Strength, Magic Defense, Remove All,
  Current EXP, Command Settings, Monaural, the shop messages...).
  `tools/gba_text_import.py` (MENU_LABELS: SNES string -> GBA menu bank
  index) writes `assets/text_gba/menu_text.en.txt` (untracked);
  `tools/encode_menu_text.py` replaces the strings and prefixes them with
  the cells they may cover (VWF_FIT): longer GBA words take more
  characters than SNES cells. Labels too wide for their cells keep the
  SNES text (none now). The currency is Gil, as on the GBA (menus and
  imported text; the SNES dialogue says GP until the full GBA script).
  Equip stat labels moved one cell left. The bg3 text pool got 16 more
  tiles (vram $6b80-$6bff, after the item description gfx; the shop
  quantity screen needed them). Tested: main menu, items and item
  details, skills, equip, relic, status, config, shop buy/sell.
- **End goal (user, 2026-12-04):** import the whole GBA script (dialogue,
  battle text, descriptions) after the menu work.
- **GBA Config screen (M3, fd8ba84):** one list of 12 options that
  scrolls row by row (no pages; window colour rows removed), arrows for
  more above/below, option name in a top-left title window. A enters
  value mode (cursor on the value, help shows the GBA text for it); A on
  Shortcut / Multiple opens command arrange / controller menu, A on
  Bestiary opens it; left/right change values in both modes. Help is 3
  lines 12 px apart (HDMA ch7 on BG3 vscroll). Per frame only BG3 plus
  dirty BG1 rows are sent (no vblank overrun). Code in
  `src/menu/config_gba.asm`; its tables and texts are in the bestiary
  bank (bank $c3 is full). Stereo/Mono and Single/Multiple have no GBA
  value text (own fallback wording).
- **GBA main menu (M3, 6664fc2):** each character's class next to the
  name (GBA menu text; also on the command arrange screen); right column
  with the commands, a location window and Time/Steps/Gil. Formation is
  the 8th command (between Status and Config): it is the SNES Order
  screen, so it opens that (Left still works too). The location window
  shows the current map's GBA name, one or two lines
  (`assets/data/vwf/locations.bin`, made at build, not committed); a BG3
  vscroll HDMA table keeps the 8 commands 13 px apart and centres
  one-line names. Time is right-aligned like Steps and Gil. Code in
  `src/menu/main_gba.asm` (bestiary bank). Quicksave (GBA suspend save)
  is not ported: not needed (user, 2026-12-04). Save/Load screens not
  yet rechecked with the new windows.
- **GBA Items screen (M3, 9e23c31):** option bar (Use, Sort, Rare) left,
  title right; the list in two columns (name, colon, quantity, no type
  column, no item count) right under the bar; the description in a window
  at the bottom. The colosseum item screen uses the same layout; the shop's
  sell list is two columns but keeps its SNES place until the shop layout.
  Scroll tables and list cursor positions are chosen by menu type in
  `src/menu/item_gba.asm` (bestiary bank). Fixed: scrolling a long item list
  garbled or blanked rows (a frame waiting for text tiles skipped a scroll
  step). Known: a stray "C" at the right of the rare items' first row
  (older).
- **GBA item-use screen (M3, 9b7e478):** the party on the left (same place
  as the main menu); on the right "Use on whom?", the item with "Stocked"
  and its count, the description and an A Confirm / B Back box (GBA button
  icons drawn as the letters A/B). The description keeps the SNES
  description font, word wrapped in lines of 9 tiles (up to 5 lines; Remedy
  needs 5). The item list's BG3 scroll HDMA is off on this screen. Tested:
  using a Potion (HP and stock update, last one returns to the list), B
  back to the list, long description. Bank $c3: 109 bytes free.
- **GBA Skills screen, part 1 (M3, e2ca1f0):** options window top left
  (Espers/Magic, then Bushido/Blitz/Lore/Rage/Dance), the character block
  to its right (portrait, name, class or status, LV/HP/MP, equipped esper
  on row 2 with the SNES esper-slot hand pointing at it), the list below
  with a GBA title per skill type (Magic, Bushido, Blitz, Lore, Rage,
  Dance, Espers) and the description at the bottom with "MP Cost" beside
  it. The list moved up 40 px (`SKILLS_LIST_DY`); cursor rows, scroll
  arrows and the BG1/BG3 HDMA tables follow it. Esper detail: cursors
  shifted, "Acquisition Rate"/"Progress" labels from the GBA menu text.
  Same pass: the item-use item name lines up with "Stocked". Tested: every
  list, esper detail, R to switch characters, B back; regression set,
  item-use and release build. Bank $c3: 117 bytes free.
- **GBA Skills screen, part 2 (M3, 931a696):** espers in 3 columns (11
  rows, 8 shown), names only, the selected esper's MP cost beside the
  description; Leviathan shows its full GBA name (short/full pairs for
  the added espers in `tools/gba_text_import.py`). Spell target select in
  the item-use layout: party left; "Use on whom?", the caster and the
  spell, the description (wrapped to 9 tiles) with a teal MP Cost, and
  A Confirm / B Back on the right (`DrawTargetMenuGBA`, shared with
  items). L/R button icons on the option and character windows of the
  skills menu (our own 8x8 tiles in blank small-font codes $eb-$ee; the
  SNES already switches characters with L/R). Fixed on the way: the
  esper detail returned to a 2-column list (wrong names after
  scrolling) and put the scroll arrow on the window border. Tested:
  esper list scroll to the last row, detail and back, Cure on one and on
  all, B back, L/R; regression set, item-use and release build. Bank
  $c3: 80 bytes free. Left for the script import: the GBA attack name
  before the esper description ("Judgment Bolt:").
- **GBA Equip/Relic screen (M3, 2e50f43):** options 2x2 with the title
  window (Equip/Remove/Relic, teal, centered by a BG3 HDMA scroll), slots
  with the portrait on the right, the item list with ": nn" quantities
  beside the stats and their preview arrows (9 rows), and a one-line
  description of the selected slot or list item (lines joined; empty for
  items the SNES has no description for). L/R icons, "Equipment changed /
  Optimum" messages. Option, slot and description texts are in the BG1 B
  buffer (BG1 HDMA picks rows), stats and title in BG3; the hidden list
  shows a cleared BG1A. New `src/menu/equip_gba.asm` (bestiary bank).
  Fixed on the way: the tilemap DMA overran vblank (HDMA disabled for the
  frame, garbled layout), now BG1 and BG3 alternate frames on this screen
  (`VWF_ALTDMA`). Tested: options, slot select, list, remove, optimum,
  R to switch characters, relic list and Ribbon/Gauntlet; regression set,
  item-use, Status/Skills unchanged, release build. Bank $c3: about 160
  bytes free.
- **GBA Status screen (M3, 8b62514):** portrait, name, class and EXP on
  top with the title window; page 1 with the stats, the Commands window and
  "A Next"; A flips to page 2 with the equipment and the esper, A flips
  back; L/R change character and keep the page. Gogo shows "Select Set
  commands" (SELECT opens the command list, GBA layout). New
  `src/menu/status_gba.asm` (bestiary bank). Fixed on the way: VWF bg3
  slots 288-413 were mapped one tile low (tile $001 instead of $002), so
  their text showed on every empty BG2 cell (also row 0 of Equip/Skills).
  Tested: both pages, L/R, Gogo command change, Wounded label; regression
  set unchanged in image counts, release build. Not tested: Status opened
  from party formation. Bank $c3: about 256 bytes free.
- **GBA title menu and Save/Load (M3, b0eddd3):** the load menu starts with a
  New Game / Load Game / Extra window (the GBA title menu, on plain navy;
  chosen by the user over keeping a top bar). Files are shown one at a time,
  like the main menu: party, "File n / 3", A Confirm / B Back, location,
  time, steps, gil; a star on a cleared file; "EMPTY" for an empty one;
  up/down or left/right changes file. Confirm: "Load this data?" /
  "Overwrite this save file?", cursor on No. Saving to an empty file saves
  at once. Extra: Bestiary (pick a file) and Music Player (once cleared).
  New `src/menu/save_gba.asm`; the old three-slot screen is not built in
  English (bank $c3: about 1.2 KB free). Tested with the user's save: title
  menu, file view, load, New Game, Extra/Bestiary/Music Player and back,
  save to empty file, overwrite No/Yes (SRAM checksums), regression set,
  release build. Not tested: the save-only menu (event $67), a game with no
  save at all, real hardware.
- **GBA shop (M3, f727166):** message top left, shop name top right; Buy, and
  Sell over Exit, with the gil beside them. Buy: "name : price" list and a
  window with gil, Owned and Equipped. Quantity: "name : n", price, a d-pad
  with the steps (Up +10, Down -10, Right +1, Left -1), description. Sell:
  two columns of 8 rows, description at the bottom. Party window: all
  recruited characters (user's choice); one who can equip the item raises an
  arm with a heart (the GBA can-equip marker, not Charm); a wounded one is
  drawn darker. The options/sell screen has its own bg3 scroll table. Fixed:
  the equip icon could show on an empty party slot. Tested in a debug shop:
  buy, quantity, sell, sell quantity, scrolling with 60 items, wounded
  characters, descriptions; regression set, release build. Not tested: other
  shop types in the game, the "Vendor" title (SNES name kept), real hardware.
  Known: many items have no SNES description (GBA text comes with the script
  import); only two dark palettes (a third wounded palette reuses the first).
- **GBA party select (M3, b98ee34):** message top left ("Please form n
  parties." and the GBA error messages), "Formation" top right; character
  window: name, class (or status icons / Wounded), esper, all inside the
  window; no window around the party windows. The character list keeps the
  SNES two rows of eight (the GBA scrolls one row of seven because its
  screen is shorter). Wounded characters are drawn darker (one free
  palette: a second wounded character with another palette gets the first
  one's tint; the events heal the characters before the menu, so it is
  rare). Tested on the debug build (DEBUG_PARTY=n): 1/2/3 parties, message
  and error messages, status screen and back, list swaps, placing a
  character and leaving; regression set, release build. Not tested: story
  events, real hardware.
- **Menu regression against the GBA captures (M4, 0bd8a3d):** 19 screen pairs
  compared. Fixed: Espers (name top left, no esper-slot cursor), item and
  magic target (teal title and "Stocked", portraits at the main menu
  positions), Config (narrower help window, A Confirm / B Back window).
  Kept on purpose: SNES big-font descriptions (until the script import),
  A/B written as letters, more list rows than the GBA, title menu on plain
  navy, no Quicksave, bestiary and music player screens of their own,
  battle menus untouched. Regression set and release build pass. Not
  tested: Config controller sub-menu capture, real hardware.
- **GBA script import, S1 (d20e633):** dialogue moved to banks F5-F7 (3 banks;
  the GBA dialogue is 16% bigger than the SNES one), second bank switch in
  GetDlgPtr. Still the SNES text. Tested: dialogue before, across and after
  each bank boundary (SNES text, and the GBA text for the third bank),
  regression set, release build. Plan: docs/script_import_plan.md.
- **GBA script import, S2 (f48eff7):** the whole GBA field dialogue is imported
  by default (all but 3251, the unshown button icon table). Timed pauses at
  the end of a page continue by themselves as in the SNES script. SNES
  button names in the tutorials, prologue screens condensed, long choices
  laid out by hand (approved). Tested: choice counts and name/item/Gil
  variables match the SNES entries everywhere; captures of narration,
  choices, tutorials and auto-advancing lines; regression set, release
  build. Not tested: the opera and other timed scenes in a real
  playthrough, real hardware.
- **GBA script import, S3 (9e40eed):** battle event dialogue, attack and battle
  messages and monster AI dialogue are the whole GBA lists; battle_dlg moved
  to bank F8. Tested: the lists match the SNES entry for entry, no line too
  wide; the Whelk and frozen esper intros play in the GBA wording; two-line
  attack messages shown a line at a time; regression set, release build.
  Not tested: a longer playthrough, real hardware.
- **GBA script import, S4 (e2b8881):** all description lists (items, rare
  items, magic, lore, espers, esper bonuses, bushido, blitz) are the whole GBA
  lists, drawn in the GBA small menu font with the GBA line breaks. Item and
  magic target column shows up to 6 lines; Equip/Relic shows 2 lines; esper
  attack descriptions keep the GBA "Name:" prefix. Fixed on the way: the
  description text buffer overflowed into the window tiles (moved to
  $7EA9A0); description segments moved to bank F0. Tested: captures of Items,
  item/magic target, Skills (magic, espers, lore, blitz), Equip/Relic, rare
  items and shop against the GBA; regression set, release build. Not tested:
  real hardware. (The lone "Fire" mid-list on the Magic screen is Terra's
  starting Cure + Fire in their fixed slots, as in vanilla: not a bug.)
- **GBA script import complete (S5):** docs and release ROMs updated; the text
  comes from the GBA ROM at build and is never committed.

## Opera play-test fixes and GBA fonts (2026-12-05)
- **Timed text (opera, prologue):** a timed page cut by the importer got a
  bare page break, which waits for a key: the opera hung at "Forced to wed
  the" and at the second lyric question. Centered pages over 4 lines are
  re-wrapped; timed pages are cut after a line that ends in a pause, with the
  pause's key timer (`timed_cuts`).
- **Letters before a pause:** the SNES engine copies a letter's tile only
  when the next one is drawn, so the last letters before a pause stayed hidden
  ("ear" showed "e"). A space now precedes every pause (as in the SNES script)
  unless it would push the line past the window.
- **GBA-indented lines:** lines padded with spaces for the GBA window that are
  too wide for the SNES one lose leading spaces until they fit.
- **World map after the menu:** the menu's text buffers live in bank $7F,
  where the world map keeps its tilemap; leaving the menu now reloads the
  tilemap (no garbage).
- **Formation title:** the main menu's bg3 scroll HDMA moved the old Order
  label onto the window border; now centered in its window.
- **GBA dialogue font (docs/dialogue_font_audit.md):** field dialogue and
  battle text (messages, monster dialogue, attack names) draw the GBA
  dialogue font with the GBA's own shadow (`src/ex/dlg_font_ex.asm`; data
  from your GBA ROM at build by `tools/gba_dlg_font.py`, untracked). Widths
  are the GBA's, so the importer wraps as the GBA does: 15,213 window lines
  instead of 16,909, no page over 4 lines.
- **8x8 font:** the GBA menu font's letters, centered in the cell, replace
  the SNES small font (battle menus, the field timer, single letters).
- Tested: opera narration and aria, Ultros battle (dialogue, attack name,
  menus), Formation screen, world map after the menu; regression set,
  release build. Not tested: a longer play-through, real hardware.
- Checked, not bugs: the battle command order and the walking speed came
  from the downloaded save (its author reordered commands and gave Edgar
  Sprint Shoes).

## Battle menus drawn proportionally, part 1 (2026-12-05)
- Battle commands, character names, HP, monster names and Row/Def are drawn
  in the GBA menu font at its own widths, like the field menus, instead of one
  letter per 8-pixel cell (`src/ex/btl_vwf_ex.asm`, docs/battle_vwf_plan.md).
  Numbers are tight too but keep their right edge, so columns stay lined up.
- Text redrawn unchanged reuses its tiles; the tiles survive battle
  dialogues (sent again when the dialogue closes).
- Tested: Ultros and Whelk battles (commands, names, HP after damage, Def.,
  monster name, menus after the Whelk dialogue); regression set, release
  build. Left: lists (items, magic, lore, rages, tools...) are still in
  8-pixel cells (part 2), then a full check of every battle menu (part 3).

## Battle menus drawn proportionally, part 2: lists (2026-12-05)
- Battle lists (items, magic, lore, rages, dances, magitek, throw, equip) are
  drawn in the GBA menu font at its own widths too. Scrolling back reuses the
  tiles of rows drawn before.
- Long pages (dances, magitek) used to run out of tiles; now a list may borrow
  the tiles of the windows it covers (commands, names, HP, monster names) and
  gives them back when it closes. Text that finds no room is drawn again as
  soon as there is.
- Fixed on the way: the Rage list scrambled the screen when it opened (the
  page is drawn outside the frame interrupt, which draws text too; the two
  now take turns).
- Tested: items (scrolling down and back), magic, lore, rage, dance, magitek,
  throw, equip (hand swap and back); commands, names and HP come back right
  after each list; regression set, release build. Not reached by the tests:
  tools, espers and Bushido lists (the test party has none). Left: part 3
  (every battle menu, text colours, Gogo/Umaro, Colosseum).
- Checked the bestiary on the way (your request): its text is aligned (columns,
  right-aligned numbers, two-column statuses). Found: Omega Weapon's picture
  is broken (sprite pieces out of place, black blocks); next fix.

## Omega Weapon's picture (2026-12-05)
- Omega Weapon is a recolour of an original monster's sprite. Advance redrew
  that sprite with its pieces placed differently; the port took the original
  sprite with Advance's placement, so the pieces landed in the wrong places.
  Now a recoloured original sprite keeps its original placement.
- Same fault, same fix: Vilia (a recolour of an early-game monster).
- Tested: bestiary pages of Omega Weapon (picture whole), Kaiser Dragon and
  Dark Behemoth unchanged; both monsters now match the monster they recolour;
  regression set, release build.

## Battle menus drawn proportionally, part 3: checks, first fixes (2026-12-05)
- Checked: Tools list (two columns, scrolling), tools in the Item list,
  Bushido (gauge 1-8, grey without a katana as in the original), the esper
  window (Up at the top of the Magic list, only when the esper is affordable,
  as in the original).
- Fixed: the current/max MP box showed blocks instead of numbers (every Magic
  list since part 1): that box is copied to another background layer where
  the proportional tiles mean nothing; its numbers stay in the fixed digits.
- Fixed: the esper window showed "'8ic" before the MP cost (two leftover
  Japanese characters, blank in the English font, now drawn blank).
- Tested: same steps on the Dec 2 ROM for comparison; lists of part 2 again
  (magic, items, equip, throw/tools/Bushido/summon); regression set, release
  build. Left: Gogo and Umaro, the Colosseum, morph and condemned gauges.
- Then checked, all fine: Gogo (Mimic first, his menu as the others), Umaro
  (no menu, as in the original), Trance and Revert with Terra's trance gauge
  in place of her time gauge, a Colosseum battle (one fighter, no menu, the
  monster's and the fighter's names), Condemned (same as the Dec 2 ROM).
  Part 3 complete; left for the GBA fonts: the ending.

## Ending font (2026-12-06)
- The ending's titles and names use their own serif capitals (small 8x16
  and large letters). Advance keeps that font in the SNES compressed format
  and uses it for its own staff roll (same letter codes); decompressed it is
  identical to the SNES font, tile for tile. Nothing to replace.
- The ending's other text uses the 8x8 font, already Advance's.
- So every font in the game is now Advance's.

## Full GBA names in battle (2026-12-06)
- Battle menus now show the full GBA name wherever it fits, as the field
  menus do: items (Thief's Knife, Lightning Scroll, Miracle Shoes, Behemoth
  Suit), spells (Blizzard, Thunder), rages (Magna Roader, Brachiosaur),
  monster names (Great Behemoth, Silver Lobo, Land Grillon), equipment
  (Paladin's Shield). Where the full name doesn't fit, the short one stays.
- The attack names shown at the top of the screen (large font) now use the
  full GBA name too (see the next section).
- Tested: item, magic, rage and equip lists, three battles' monster windows,
  the earlier list checks, regression set, release build.

## Battle screen compared with Advance; monster counts (2026-12-06)
- Checked a real Advance battle (your cleared save, a random battle near
  Kefka's Tower): the party window shows name, HP and the time gauge, no MP,
  as on the SNES.
- Added from Advance: the monster window shows how many monsters share a
  name ("Desert Hare 3", "Land Grillon 2"), in the window's last column,
  only for two or more, and the number goes down as they fall (none in the
  Chadarnook battle, as in the Japanese SNES version, which already had it).
- Row/Defend: the same small windows as Advance (Left: Row over the top
  left of the command window, Right: over its top right); the right one now
  says "Defend" as in Advance (was "Def."), in the same window.
- Tested: four battles (3, 2+1, 1+1+1 and 2 monsters), a count going from
  3 to 2 to none, regression set, release build.

## Full names in the attack window (2026-12-06)
- The window at the top of the battle screen that names the attack, spell,
  item or esper now shows the full GBA name ("Thundara" was "Thdara",
  "Auto Crossbow" was "AutoCrossbow", "Raging Fist" was "RagingFist").
  Names that were never shortened are unchanged ("Cockatrice", "Cat Rain").
- Tested: a spell, a tool, a blitz, a throw ("Lightning Scroll", the
  longest tested), a dance step and a summon in battle,
  regression set, release build.

## Dash animation (2026-12-06)
- At the fastest dash (Sprint Shoes + dash, 4 pixels a frame) the walking
  pose changed every 2 frames (stride, standing, other stride, standing),
  so the legs flickered. Advance, captured with your cleared save and the
  Sprint Shoes forced, shows only the two strides at that speed, switching
  every 16 pixels; we now do the same for the party (`ObjWalkPose_ext`,
  `ex/dash_ex.asm`). Slower speeds were already the same as Advance.
- Tested: per-frame pose logs of Advance (`build/p8/gpose.sh`) and of
  ours before/after (`dpose.sh`) match left, right and down; dash speed test
  (`dashrun4.sh`), regression set, release build.

## Airship landing at the den; your Advance save converted (2026-12-06)
- **Bug fixed:** the Dragons' Den could never be entered. Its landing tiles
  (x 49-53, y 5-10) are mountains, and the vanilla "can't land here" test
  ran before the den / Soul Shrine check, so B did nothing there. The check
  now runs first (`world/init.asm` `LandAirship`), as in Advance. The Soul
  Shrine island was not affected (its tiles allow landing).
- Earlier den landing tests pressed A (A flies forward; B lands), so they
  never showed this.
- Tested with your converted save: take the wheel on the Falcon deck, B at
  the den lands on map `$0E3` ("All right. We're going in!", then the
  3-party menu); B at the Soul Shrine (with Kaiser marked beaten in a test
  copy) lands on map `$0E5`; B on open ground lands as before. Regression
  set and release build pass.
- **Save conversion** (`build/p8/mksrm.py`, local only, not committed):
  Advance keeps `$1600-$1FFF` in the SNES layout except the block at
  `$1869`: learned magic is there (12 characters x 64 bytes, 57 spells + 7
  padding); the inventory (288 slots), the esper bits and the current party
  are in its extended area at `0x02039000`; names use its own text encoding.
  The converter puts each in our places (spells 54-56 in `SPELL_EX_LEARN`),
  plus extended event bits, bestiary kills and the cleared flag.

## Spell target window; MP per level (2026-12-06)
- **Spell target screen:** the spell's icon sat on the left border of the
  spell window. The name now starts one column in, under the caster's name
  (the item target screen was already right: consumables have no icon).
- **MP gained per level:** Advance uses the Japanese table (GBA `0x62AA54`),
  not the one of the SNES English release, which gives less MP at most
  levels (+5 instead of +7 at level 4). The English build now uses the
  Japanese table. The EXP and HP tables were already the same as Advance's.

## Bestiary: Advance's screens one to one (2026-12-06)
Your request: the SNES-style bestiary is gone; the screens are now ported
from Advance (plan: build/p8/bestiary_gba_port_plan.md, local).
- **List:** windows "Bestiary", "Monsters Slain NN %" (12-pixel dialogue
  font, as Advance), the list and a help bar ((A) Select, (B) Back). Three
  stars before each slain monster, with Advance's colour cycle (17 steps of
  4 frames); "??????" and no count for monsters never slain; spaced digits;
  L/R tabs; up/down arrows when there is more above/below. It scrolls like
  Advance: up/down move one entry and wrap 1 <-> 384, L/R and left/right
  jump 9.
- **Detail:** name window (big font, centred), picture window (monster over
  its battle background, cut to the window) with L/R tabs, help bar
  ((A) More, (B) Back) and the right panel. A cycles stats / elements /
  type and status immunity; L/R and left/right go to the previous/next
  slain monster. Advance's labels in yellow, values right-aligned.
- **As Advance:** equipment icons before steal/drop names; an item listed
  twice (Goddess: Excalibur, Excalibur) shows once; "???" for the stats,
  steal and drops of the entries Advance hides (order table flag: Kefka 365
  and entry 383).
- **Fixed on the way:** a mode slip in the list's down key (crash), text
  tiles overwritten by big pictures (the detail now keeps text out of the
  picture's tiles), window/HDMA/palette restore on leaving (Config, load
  screen).
- Tested: Config and load-screen entry and return, list scrolling and
  paging, details (Guard, Wererat, Demon, Goddess, dragons, Kefka, tier part
  Magic), a sweep of 300+ details for garbage, music player unchanged, main
  menu afterwards.
- **Scroll arrows (added after):** as Advance, they switch between its two
  arrow frames, the small filled arrow for 16 frames and the outlined one
  for 8 (measured on GBA captures). The outlined frame's two dark grey
  pixels are black (no slot for them in the arrow's 2-bit palette).
  Tested: frame captures of both arrows, list/detail/Config/main menu.
- Not done: Advance's per-monster picture offsets (order table x/y).

## Missing
| Area | What is left |
|---|---|
| Bestiary and music player | P8a done (kill counters), P8b done (bestiary screens in Config), P8c done (monster picture on its battle background; tier parts show the tier art with the hand cursor; Config row shows slain/total), P8d done (load screen Extra: bestiary per save file), P8e done (music player under Extra, 83 songs, unlocked by a cleared save); complete (docs/bestiary_music_plan.md) |
| Advance's 177 rewritten original events | Not ported; audited: no new content depends on them, only censorship is the Celes punch (see advance_rewrites_audit.md) |
| GBA fonts | Every SNES font replaced (your decision): dialogue, battle text, the 8x8 font and the battle menus and lists (drawn proportionally) done; every battle menu checked (part 3); the ending font is the same in Advance (checked) |
| Retranslation | Done: the whole GBA script is imported at build (names, menus, dialogue, battle text, descriptions; docs/script_import_plan.md). Out of scope: the ending's staff roll and cast text |

## Known gaps in finished work
- New items: new weapons reuse the fight animation of a similar SNES weapon (Advance adds none); Gogo mimicking
  a throw of an item `$100`+ throws the SNES item with the same low byte.
- New espers reuse SNES summon animations.
- New monsters: special attack names and AI dialogue (Gilgamesh, Glutturn, Malboro Menace, the Soul Shrine dragons: monster_dlg `$8D`-`$9F`) come from the GBA ROM at build (`tools/gba_text_import.py`); the new monsters use no battle events.

## Compared with the unmodified ROM (2026-12-04)
- Build with the intentional bug fixes and GBA data changes off, same start state, random numbers pinned to the call count.
- Found and fixed: monster physical attacks could load a garbage weapon animation (`WeaponAnimNum_ext` read a hand list entry for monsters).
- 22 battles with no player input: same random-number calls and outcomes.
- 88 battles with scripted input: 79 identical up to the end of the battle; 6 more once input was counted from the first random number; 1 differs only in the frame a change was sampled; 1 (Jump) identical with extra CPU time; 1 (Steal, formation `$100`) matches with extra CPU time only for its opening, and differs later at normal speed (probably input timing, not proven).
- Menus (main, items, skills, equip, relic, status, config): same apart from the added Bestiary row and blinking cursors.

## Not tested
- Original story events compared run against run.
- A real play-through: the den (puzzle order, after battles) and the P4 scenes in the right story state
  (landing and the party menu are tested; the rest is for your play-test with the converted save).
- The ending movie and "the end" with the real ending song (tested with faked sound sync).
- Playing the Soul Shrine by hand through its NPC; losing there.
- Fleeing Gigantuar; counting real Cactrot kills.
- Real hardware (FXPak).
- Music player: songs checked for sound only, not by ear.

- **Detail picture fills its area (after):** the picture used to sit inside
  the window frame's padding, so dark strips showed on its left, right and
  bottom. As in Advance it now fills columns 1-15, rows 3-24 edge to edge,
  with the L/R tabs drawn over its top corners; the tier-part cursor offsets
  moved up 8 pixels with the art. A sweep of all entries never ran out of
  picture tiles (execution watches on both overflow paths stayed at zero).
  Tested: sweep contact sheets, Wererat/Demon/Red Dragon/Kefka details.
- **Field backdrop colour (as Advance):** the SNES forces the field
  backdrop (colour 0) to black, which showed as black strips above and under
  the Grand Cavern's wooden decks. Advance picks it on every field map load
  (GBA 0x08143270): the first pixel of bg character 1, in the palette of the
  first tile formation entry that uses character 1 (palette 0 if none), and
  copies that colour of the active palette to the backdrop every frame
  (0x081432CC). `src/ex/backdrop_ex.asm` does the same (offset kept in
  $1ebe, unused; hooks in LoadMap and UpdatePalAnim). Checked against the
  GBA on maps 1A0/1A3/1A4/1A8 (same colours) and on all 429 maps (all very
  dark, max 5/31 per channel). Side effect: the masked 8-pixel left/right
  columns show that colour instead of pure black; Advance crops them.
- **Backdrop fix:** the per-frame and map-load backdrop routines returned
  with the accumulator's high byte not clear and the index registers
  changed. The field loop assumes both, so in some states the game ran at a
  quarter of its speed. Both routines now keep X/Y and return with A = 0.
  Rule for `_ext` routines called from field code: return with the
  accumulator's high byte clear and the index registers kept.
- **Backdrop index moved:** it was kept at $1ebe, which the disassembly
  calls unused, but $1ebe-$1ebf are event switches $1f0-$1ff, and
  Advance's Kaiser floor sets $1f0-$1f2. After the Kaiser fight the index
  was corrupted (red backdrop) and the backdrop write could flip those
  switches. It now lives in a free word of the extra save block
  (SAVE_EX_LIVE + $0e). Tested: Kaiser fight, Diabolos, exit, Grand Cavern.
- **Menu windows lighter (user choice, 2026-12-07):** on the GBA, menus and
  dialogue windows share one dark navy gradient; the port had Advance's dark
  menus but the SNES-light dialogue window. The menus now use the SNES window
  gradient again (`MENU_GBA_DARK = 0` in `src/menu/menu_init_2.asm`; 1 brings
  Advance's darkening back), the same blue as the dialogue and battle windows.
- **Menu screen changes in one frame (shop flicker fix):** when text tilemaps
  waited for their VWF tiles, the menu NMI turned HDMA off (UpdatePPU) and
  WaitVblank, held back a frame, did not turn it on again: no window gradient
  and wrong BG3 row scroll for a frame or two, seen as a flash when picking an
  item to buy. The NMI now re-enables HDMA itself, and while a tilemap waits
  for tiles it holds both tilemaps and the scroll registers, so the window
  layer and the new text switch in the same frame (`VwfTfr_ext` returns tile
  waits in bits 2-3, apart from the alternate-frame bits). Tested: shop buy
  frame by frame (no transient frames), item list scrolling, equip, config,
  bestiary.
- **Tests 2026-12-07 (scripted, release and debug ROMs):**
  - Gogo (Mime, in Locke's slot): Status shows Select Set commands; Select
    on Mimic does nothing (fixed slot), on another slot opens the SNES side
    list (Attack, Magic, Items, Bushido, Tools, Slot), A sets it; Equip
    lists and stat changes. Mimic in battle was checked in B3. Advance's
    look of the command list (the SNES pan here) not compared.
  - Shops: armor, relic, item, Figaro (half price only for Edgar, not in
    the party) and vendor ("Vendor" title): greeting, list, quantity,
    purchase, gil; the redraw bug below found here.
  - Save-only menu (event $67) in its real place, map $0DF after "the
    end": Save cleared game data? Yes, save screen, slot saved, title
    screen. The save loads with the star (cleared) and Extra shows the
    Music Player. Called on its own (not as Advance uses it) the field
    is not reloaded afterwards (garbled until the next map load); harmless
    since $66 (title) always follows.
  - No save file: A on the title starts a new game (SNES behaviour).
  - Cactuar: a Cactrot battle won counts 1 (SAVE_EX $50); with 10 kills
    world tile (63,192) gives Gigantuar (formation $27F, "Can't run
    away!" from the GBA formation flags); losing: game over; winning: map
    $1AF "Look! Magicite!", xbit $61 set (no more Gigantuar).
  - Party select: Status from it and back, "Party must have at least 1
    member!", A on an empty slot: the SNES invalid-choice mosaic.
  - Event sweep: every field event of maps $005-$19F (1682 trigger and
    NPC events, 280 maps), each called from a snapshot of its map taken
    from the cleared save (story state of that save, monsters auto-won).
    1472 finish (181 of them after the harness saw a non-event pointer
    for a moment: menus, battles and map loads reuse those bytes); the
    other 210 don't finish in 1200 frames: 44 open a menu (shops, party,
    names), 32 go to the world map or a vehicle, 26 have longer battles,
    25 wait at a dialogue choice, 83 are scenes out of their story order
    (waiting for objects that aren't there, or fading out and ending).
    Their screenshots show normal maps and text; no crash or broken
    graphics. Tools: build/p8 mkevsweep.py, evsweep.sh, evclass.py.
  - "The end" with the real ending song (Ending Theme 2 then $BB): THE
    END appears at the song's marker, stars, A fades to the save prompt.
    With the .msu/.pcm files: the opening movie at power-on (Start skips
    it) and the ending movie from $BB (the opera, Celes, the coin, Kefka),
    then THE END as above.
  - Window patterns 1-8 with the save's colours: menus, field dialogue
    (after the menu closes, as the SNES) and battle windows.
  - Soul Shrine through its NPC (cleared save, Setzer alone, real
    battles): the set's battles start; losing runs Advance's loss scene
    (map $005) and the load screen. A won set needs a real party.
    Again with the den party (Terra, Celes, Sabin; Edgar down): battles
    $019 and $09F (Daedalus, Ahriman) run with their AI; the party falls
    in the second, Advance's loss scene, the title, the Load Game screen.
    A on an EMPTY file there: buzzer and the SNES invalid-choice mosaic.
    Full set on the release ROM (build/p8 shrine4.sh: monsters auto-killed,
    party kept alive with denrun HEAL=1): the battles chain without the field
    between them, HP carries over as in Advance, the order runs $019, $09F,
    $0F6, $140 ... $1C6, $1E4, $27C, $27D (Kaiser Dragon) and the set ends
    back at the NPC (a new set starts from $019). Without the help a lone
    Setzer falls to final attacks around $140-$169. Prizes not checked.
  - Kefka's Tower from the cleared save (build/p8 kt3.sh, fb2.sh; battles
    auto-won): the airship entry scene, "Please form 3 parties." (pick,
    place, swap, B), the tower map $14E, Y cycling the three parties (each
    at its own place); from there the final scene (map $150, Kefka, the
    statues, the Light of Judgment), "Decide battle participation order."
    (Reset, four members, End), the tiered final battle (formation $1D7)
    up to Kefka, the escape and the ending vignettes with the names. Not
    run: walking the tower and its switches. Its event battles from inside
    the tower (tb1.sh, real AI, party kept alive): groups 98-100 (the
    statues Fiend, Goddess, Demon), 112 (Ultima Buster and its lines), 114
    (Inferno, Rahu, Ketu), 135/136 (Gold and Skull Dragon), 140 (Guardian).
  - Phoenix Cave from the cleared save (pc1.sh): "Please form 2 parties.",
    map $13E, Y switching. The Locke scene called out of order stops in
    Kohlingen waiting for NPCs of its story state (the save is past it).
  - New game by script (RC1, real battles, party kept alive; build/p8
    pt.sh/ptrun.sh, states pt*.mss): title, intro, the Magitek march and its
    battles (Magitek menu), the mines (Megalodoth guards, Whelk = "Ymir"),
    the frozen Esper, Arvis and Terra's naming, the fall and the Vector
    flashback with Kefka, Locke's rescue, the moogle defense (three
    parties, Y switching, Guard Leader boss), Figaro Castle to the throne
    room (Edgar's naming) and Kefka's arrival. No game bug seen. Stopped
    there (user decision): driving the story by script costs too much per
    scene; the rest is the user's play-through.
  - Script play-through, continued (party at 99, all stats 99, back row):
    Figaro escape, South Figaro, Mt. Kolts (Vargas, Sabin joins), the
    Returners (Banon's question), Lethe River (three choices: board Yes,
    Left, Left; GBA text pages the question before the list, cursor moves
    with Down), Ultros and Sabin swept away, the scenario room (pick by
    talking to the group), Sabin's scenario: Shadow joins, Imperial Camp
    (Leo, Kefka x2 and the chase, Templars, Star Pendant chest with the
    Doberman fight), Doma (Cyan's naming, Captain), the poisoning, Doma
    Castle (throne room, Remedy pot, Cyan's charge), camp fights with Cyan.
    One game bug found and fixed (battle freeze, below); everything else
    played as in vanilla with GBA text.
  - Fixed: a battle could freeze for good (screen held, input dead) when an
    NMI arrived inside BtlVwfFlush_ext: the nested call cleared the main
    thread's BV_OWNNMI, so zNMIState stayed 1 and the battle NMI never ran
    again. The owner flag now lives on the stack (pea 1/pea 0, pla at
    @Done), so each call gives back only what it took.
  - Dragon's Den bosses, all 20 new formations ($26C-$280) from the den
    savestate, real AI, party on Fight: Earth Eater, Gargantua, Malboro
    Menace, Abyss Worm, Dark Behemoth, Flan Princess x5, Plague, Neslugs,
    Omega Weapon, the eight dragons, Kaiser Dragon, Gilgamesh, Leviathan.
    Their attack names show (Meltdown, MegaBerserk, Freezeburst,
    Magnitude8, Quake...), Advance's "The party has fallen..." on a wipe
    (its window opens a frame before the text). Every den battle in the
    event scripts (145) is followed by the loss check that runs the
    game over scene. Monster AI lines $8D-$9F are in the built table
    (Earth Dragon's at low HP not reached in these runs). Balance not
    judged: the party lost most fights.
  - Battle esper list with the real party (Gilgamesh summoned; its name
    "???" is the GBA text), Slot reels, GBA spell names.
  - Battle regression (engine-only ROM against vanilla, 22 formations x 4
    command sets): the port's battle menus become ready a few frames later
    and the ATB keeps running, so free runs drift in turn order (60/88
    same per actor). With the other side's ATB frozen (only monsters, or
    only party slot 0 acting) 94/110 match; the rest show the same final
    HP with an extra in-between value (multi-hit damage shown on another
    frame), runs cut by the frame limit, or two monsters acting in the
    other order (animation lengths). The random-number callers are the
    same up to the first order change, with the same results.
- **Gogo's Mimic of a thrown item $100+ (fixed 2026-12-07):** the mimic
  data keeps only the item's low byte, so a mimicked Throw of Longinus
  ($104) threw the SNES item $04 (Thief's Knife). SaveMimicAction now saves
  the throw's 9th bit (MIMIC_HI, from THROW_GFX_HI) and LoadMimicAction gives
  it to the mimicking character's THROW_HI (`src/ex/items_btl.asm`,
  `src/battle/action_1.asm`). Tested: Terra throws Longinus, the next
  character's Mimic throws Longinus too (name, item data, damage); the old
  ROM showed Thief's Knife. Test: build/p8 mimrun.sh (all characters get
  Mimic/Throw/Jump/Item; Mimic needs a second A, like the vanilla menu).
- **Stray "C" on the rare items page (fixed 2026-12-07):** Advance marks
  the eight dragons tablet (read after getting Crusader) with switch $1E4,
  which on the SNES is rare item bit 20, one past the 20 rare items. The
  list took it as an item; its name read ran past the name table (twelve
  blanks and the "C" of the next data, at column 30) and its description
  wrapped to Cider's. GetRareItemList (`src/menu/item.asm`) now reads only
  bits 0-19. Tested on the rare items page (debug start: Pendant only).
- **Changed numbers not redrawn (fixed 2026-12-07):** the proportional
  text caches (menus `src/menu/vwf.asm`, battle `src/ex/btl_vwf_ex.asm`)
  reuse a run's tiles when its fingerprint is unchanged, and the
  fingerprint was rol + character: "8800" and "9600" (or the gil totals
  3878173 and 3868573) got the same one, so the shop kept showing the old
  price and the old gil after buying. Any two numbers with 2a + b = 2c + d
  in a row could do it (HP 120 and 112 in battle too). The fingerprint is
  now fingerprint * 33 + character (no clash for up to three changed digits;
  the long-name table, `tools/gba_text_import.py`, uses the same). Tested:
  armor shop buy (quantity 1/11/12/13, gil after), battle item and magic
  lists with full names.
- **Config exactly as Advance (user choice, 2026-12-07):** checked against
  GBA captures. Two pages of 8 rows, flipped at once with the arrows on
  the list border: Battle Mode, Battle Speed, Battle Messages, Command
  Settings, ATB Gauge, Reequip, Cursor Position, Auto-Dash / Magic Order
  ("1 … Healing" lines), Window Pattern 1-8, Font Color, Window Colors,
  Bestiary (no count). Sound and Controller are gone (stereo stays on), so
  is the command arrange screen (Shortcut uses the default layout). As the
  GBA: left/right do nothing on a name; A puts the cursor on the value and
  the name's cursor stays (flashing here, dim on the GBA); left/right move
  it with wrap-around, the help shows that value, Magic Order and Window
  Pattern show it at once; A sets it, B goes back unchanged. Font Color and
  Window Colors open a colour screen (fade): R/G/B bars in red, green and
  blue, the pattern's 7 colours with an arrow (L/R pick one, wrapping),
  Right/Left more/less, Select the default colours (raw Select: the menus'
  button map turns it into R), A keeps the changes, B undoes them. The GBA's
  button icons in the panel are words ("Right: More"). Labels one column
  right of the old ones, clear of the hand cursor; the title windows one
  row tall, as the GBA, so the 8 rows fit inside the list. The menus had
  window 1 and its default colours forced; they now use the save's pattern
  and colours, as the field dialogue and battle always did (save slots show
  each file's pattern, SNES code, not tested yet), and the menu backdrop is
  the pattern's colour 7. Code:
  `src/menu/config_gba.asm` (colour screen: menu states $50/$51, the SNES
  page scroll), dead English paths of the SNES config left out of bank
  $c3 (about 1.2 KB free now). Tested on the debug ROM: every row, value
  pick/cancel/commit, page flip, magic order and pattern previews, both
  colour screens (change, L/R, Select, A, B), bestiary and back.

## Shop party window corrected against the Advance game itself (2026-12-21)

The M3 shop and party select work (f727166, b98ee34) had three things Advance does not
have. Checked by opening Advance's own menus in the emulator: it keeps the SNES menu
variables ($0200 menu type, 3 shop, 4 party select; $0201 shop number) at the same place in
its work ram, so holding them while Start opens the menu shows any shop.

- The raised arm was held still. Advance: normal and raised, 16 frames each, as on the SNES.
- A pink heart marked everyone who can equip the item. It was Advance's small red down
  arrow. Advance: green up arrow (better), red down arrow (worse), = and E, the SNES logic;
  no marker for relics. The arrows slide 4 pixels (10, 12, 10, 12 frames a step).
- Wounded characters were drawn darker in the shop and in party select. Advance's sprites
  are the same pixel for pixel with 0 hp and healed (party select grays the text only).
