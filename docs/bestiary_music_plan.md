# Bestiary and music player (P8)

Date: 2026-12-04. P8a (data and counters), P8b (bestiary screens), P8c
(monster picture), P8d (load screen Extra) and P8e (music player) built: P8
is complete.

## How Advance does it

Checked by running the GBA ROM headless with the cleared save
(`build/p8/grun.sh`).

- **Title screen:** New Game / Load Game / **Extra**. Extra appears only
  when a save exists. Extra opens **Bestiary** (after picking a save file)
  and **Music Player**.
- **In game:** the Config menu has a **Bestiary** entry (help text 207,
  "Opens the bestiary.").

### Bestiary
- **List:** header "Monsters Slain NN%", then number, name and slain count
  per row, nine rows per page. L/R turn pages.
- **Detail pages:** L/R go to the previous/next monster; A turns the page.
  1. **Stats:** slain count, level, HP, MP, attack, defense, evasion,
     magic, magic defense, magic evasion, gil, EXP, steal (2), drops (2).
  2. **Elements:** immune to, weak against, absorbs.
  3. **Type and status:** type (humanoid, undead) and status immunity.

  The monster is drawn over its battle background.
- **Order table:** GBA `0x15CCC0`, 384 records of 8 bytes: monster id (u16),
  battle background + flags (u16), and the picture's x/y offset (2 × s16).
  There are no duplicates. 35 entries are Advance's new monsters
  (ids ≥ `$180`, up to `$1A2`).
- **Labels:** GBA menu text 226 and 2469–2513: "Bestiary", "Number Slain",
  the stat names, "Steal", "Drops", the element names, "Type", "Status
  Immunity", "??????".

### Music player
- **Screen:** title box, visualizer, channel meters Ch0–Ch8, and a "BGM
  LIST" (Up/Down select, A play, B exit).
- **Song titles:** GBA menu text 2515 + song id. Ids `$01`–`$54` follow the
  SNES numbering; some have no title (not in the list). Advance also has
  Dancing Mad 1–5 as new ids (`$58`–`$5B`, `$60`) and "Fanfare 2" (`$61`).

## Decisions (2026-12-03)
- **Access:** as in Advance.
  - The Bestiary goes in the Config menu.
  - The SNES load screen gets an **Extra** choice with Bestiary (for a
    chosen save slot) and Music Player.
- **Picture:** the monster's battle graphic over its battle background, as
  in Advance. (First decided as a plain window; changed after the tier
  part crops made the missing backgrounds stand out.)
- **Music player:** song list and now-playing title; no visualizer or meters.

## Design

### Data
- **Order table:** `assets/data/battle_ex/bestiary.bin` holds the 384
  monster ids in Advance's order. The build generates it from the user's
  GBA ROM (untracked, like `formation_reward.bin`). A reverse table (monster
  id → entry) is built at the same time.
- **Slain counters:** 384 words at `SAVE_EX_LIVE + $80` (to `$37F`). They
  are saved per slot with the rest of SAVE_EX, and old saves start at 0.
- **Counting (as Advance, GBA `$0F4B90` and `$0F4C30`):** in
  `KillCountEx_ext` at victory, colosseum included. Each slot with wound,
  petrify or zombie status adds 1. Counters stop at 32767 (bit 15 is an
  Advance flag and is kept). Formations that count extra slots:

  | Formation | Extra |
  |---|---|
  | `$183`, `$1DB`, `$275` | slot 1 |
  | `$1B0`, `$1B1`, `$273` | slots 1-2 |
  | `$1B3` | slots 1-3 |
  | `$1BA`, `$1E4` | slots 1, 2, 4 |
  | `$1CB` | slots 1, 3, 4, 5 |
  | `$1CE` | slots 1, 4, 5 |
  | `$1A8`, `$1C4` | slot 1 counts as monster `$119` |
  | `$1D7` | slot 1, and monsters `$157`-`$15F` |

  Not ported: Advance also counts slots 1-2 of formations `$1B7` and `$1DD`
  from a battle graphics script command (`$0F4ED0`).
- **Order table:** `bestiary.bin` and `bestiary_rev.bin`, made by
  `tools/gen_advance_events.py`.
- **Percentage:** entries slain at least once, out of 384.

### Text
- **Monster names:** SNES names (Advance names only for its new monsters,
  as now).
- **SNES wording** where the SNES has a label (`src/menu/menu_text.en.inc`):
  LV, HP, MP, Bat.Pwr, Defense, Evade %, Mag.Pwr, Mag.Def, MBlock%, GP,
  Exp.; the element categories No Effect, Weak pt, Absorb HP (the SNES
  item menu's); the status names (the SNES battle menu's, e.g. Psyche,
  Muddled, Wound).
- **Advance's labels** for the ones only Advance has: Bestiary, Monsters
  Slain, Number Slain (abbreviated to "No.Slain"), Steal, Drops, Elemental
  Attributes, the element names, Type, Humanoid, Undead, Status Immunity,
  "---", "??????". `tools/gen_advance_events.py` extracts them from the
  GBA ROM into `assets/data/battle_ex/bestiary_text.inc` (untracked).
- **Song titles:** Advance's titles (Advance-only text), extracted at build,
  never committed.

### Screens
- **Bestiary (built in P8b):** `src/menu/bestiary.asm`. Menu states
  `$7B`/`$7C` (unused in the SNES) hold the input code in bank `$C3`
  (415 bytes); the drawing code and data are in their own bank (`$F4`,
  segment `bestiary_code`).
  - **Config:** page 1 has a 10th row, "Bestiary" (as the Japanese
    version's 10 rows). A opens it; B in the list returns to Config.
  - **List:** header "Bestiary  Monsters Slain NNN%", then 9 rows: number,
    name, number slain (shown up to 999, as Advance). Up/down move the
    cursor and turn the page at the ends; L/R and left/right turn the
    page (43 pages, wrapping).
  - **Unslain entries:** "??????", no count, and A is refused. Checked on
    the GBA (entry 073 of the 88% save): the same; no background, picture
    or area is shown for them.
  - **Detail:** header "NNN Name  p/3". A turns the page; L/R and
    left/right go to the previous/next slain monster; B returns to the
    list with the cursor on that monster.
    1. LV, HP, MP, Bat.Pwr, Mag.Pwr, Defense, Mag.Def, Evade %, MBlock%,
       GP, Exp. (monster properties); Steal and Drops (rare, then
       common; empty slots skipped, "---" if none).
    2. Elements: No Effect (null), Weak pt, Absorb HP, two names per line.
    3. Type: Humanoid and/or Undead (monster flags `$10`/`$80`); status
       immunity for the 11 statuses Advance lists (Dark, Poison, Imp,
       Petrify, Wound, Mute, Berserk, Muddled, Psyche, Slow, Stop).
  - **Checked in the GBA code:** the type page draws Undead for bit 0 and
    Humanoid for bit 1 of a monster record built from Advance's monster
    data, which has the SNES 32-byte layout; its only type flags are
    human and undead.
- **Picture (P8c, built):** detail page 1 of 4 (the text pages are now 2-4).
  - Only the tiles the stencil marks are loaded, to VRAM `$6A00-$77FF`
    (BG1 tiles `$1A0-$27F`, unused by the menus that reach Config). The
    largest monster, Kaiser Dragon, has 210 of the 224 tiles, so nothing
    is scaled or cropped. Empty tiles use BG1 tile 0 (transparent).
  - The palette goes to BG palette 5 (unused in the menu), the picture is
    centred on its used rows and columns in the main window.
  - 3bpp and 4bpp sprites, small (8x8) and large (16x16) stencils, and
    Advance's new sprites (ids `$7000+` in MonsterGfxEx) are handled.
  - **Battle background:** as in Advance, the monster stands on the battle
    background of a place where it is found (byte 2 of Advance's order
    table, the same ids as the SNES; extracted at build time into the
    untracked `assets/data/battle_ex/bestiary_bg.bin`). It is drawn on BG2
    (the window layer) under the monster and fills the main window:
    columns 2-29 of its tilemap, its 19 rows plus the last one repeated.
    - The tilemap and graphics are decompressed from the SNES battle data
      at run time (`Decompress_ext`, as the Colosseum menu does) into the
      BG1/BG2 screen C/D buffers, cleared afterwards. Nothing is stored.
    - Only the tiles the window shows are loaded (up to 307, Field WoB):
      first to VRAM `$1800-$1FFF` and `$0800-$0FFF` (the screens C/D of BG2
      and BG1: unused by Config, reloaded by the menus that use them), then
      down from the top of the picture VRAM above the monster's tiles. The
      worst entry needs 210 of the 224.
    - Battle palettes 5-7 go to BG palettes 2-4 (only palette 0 has text
      on this page). The window gradient (color math on BG2) is turned off
      on the main window's lines with a picture-page HDMA table.
  - The uploads need the screen off, so page 1 is drawn by BestiaryInit
    after a fade out, and leaving it fades too (A to page 2, B to the
    list). BestiaryInit restores the text palettes and the gradient table.
    Pages 2-4 and the list redraw each other without a fade.
  - **Final battle tier parts** (`$157-$15F`, entries 356-364): their
    sprite entry is a placeholder (the sprite of monster `$26`, on SNES
    and GBA alike). Advance flags these entries (order table bytes 4-7 =
    `00 0N 80 01`) and shows the tier battle art with the hand cursor
    pointing at the part. The SNES shows the tier's battle background the
    same way (no monster sprite) with the menu cursor at the hand position
    measured on the GBA (within about 2 px; `BestTierCursor`). The cursor
    is shown on page 1 only.
  - **Config row:** Bestiary shows the number of monsters slain and the
    number of entries (`12/384`), so the cursor points at a value like the
    other options.
  - Tested headless: all 384 pictures (contact sheet), the tier parts,
    page cycle and fades, L/R, return to Config and the main menu, and
    the Item menu afterwards.
- **Load screen Extra (P8d, built):** the title box reads "New Game  Extra";
  left/right choose, the cursor points at the word.
  - **Extra:** the box becomes "Bestiary  Music Player" (Music Player is gray
    and refused until P8e; enabled there). B goes back.
  - **Bestiary:** "Choose a file", the cursor moves over the three files
    (starting on the last one saved); empty files are refused; B goes back.
    The list opens with that file's counts, B in the list returns to the file
    choice with the cursor on the same file.
  - The counts are read from the slot's SAVE_EX copy (`$31:6000 + slot ×
    $400`); the live block and the game data are never written, so New Game
    or loading a file afterwards is unaffected. A file saved before the
    extended block existed shows 0%.
  - `BestiaryInit` sets up what the config menu would have (window gradient,
    BG1 layout, scrolls) when opened from the load screen, and the load
    screen init restores its own.
  - New variables: `zBKillOfs`, `zLoadMode`, `zTopSel` (zero page `$D2`).
  - Tested headless with a real cleared-game-era save: every step above, an
    empty file, an old save (0%, locked), New Game after viewing, loading the
    file afterwards (Config shows the loaded counts); the load screen is
    pixel-identical after a bestiary round trip and differs from the previous
    build only in the title row; the Config bestiary is pixel-identical.

- **Music player (P8e, built):** load screen Extra → Music Player
  (`src/menu/music.asm`). Works with or without saved files.
  - 83 songs (SNES ids `$01`-`$54`; `$51` is skipped, it points at silence),
    6 per page, 14 pages. Up/down move, L/R and left/right turn the page,
    A plays, B returns to Extra. The song playing is teal in the list and
    named in the "Now Playing" box.
  - Leaving starts the title music again, only if a song was chosen.
  - Titles are Advance's, extracted at build into the untracked
    `assets/data/battle_ex/music_text.inc`. Own titles for the songs Advance
    leaves unnamed and for `$3B`/`$3C`. "&" is written "and" (the menu font
    has no ampersand).
  - It shares the bestiary's menu states (`zBestMode` = `$80`); new variable
    `zSong`.
  - Tested headless: paging and wrap, play, exit and re-entry; all 83 songs
    produce sound (DSP voices sampled); the sound commands show the title
    music restored; the load bestiary differs from P8d only in the title row.

## Phases

| Phase | Work | Test | Model |
|---|---|---|---|
| P8a | Order table + reverse table, slain counters, counting hook | Kill monsters (headless); counters rise; save/load keeps them; old save reads 0 | Sonnet · high |
| P8b (done) | Bestiary list and detail pages (text), Config entry | Screenshots of list, paging, 3 pages, L/R, unslain entries, 100%, Advance monsters | Opus · high |
| P8c (done) | Monster picture on the detail page | Screenshots of small, large and new (Advance) monsters | Opus · high |
| P8d (done) | Load screen Extra: Bestiary for a slot, Music Player entry | Load screen with and without saves; slot bestiary matches in-game | Sonnet · high |
| P8e (done) | Music player screen | Every listed song plays; exit restores the title | Sonnet · medium |

Each phase is built, tested headless and committed on its own.

## Open questions
- **Counting:** formations `$1B7`/`$1DD` (see above). Escaped battles don't
  count: the routine runs at victory.
- **Unslain entries:** checked on the GBA: "??????", no count, locked
  (A does nothing). Advance has no area text for the bestiary; the
  battle background is only drawn behind a slain monster's picture (it
  comes from the order table, per entry).
- **Song ids:** for `$3B`/`$3C` Advance's titles ("From That Day On",
  "Catastrophe") don't match how the SNES code uses them (a boss battle
  song, a train braking effect), so the player shows "Dancing Mad 1-3" and
  "Train Braking". Worth confirming by ear.
