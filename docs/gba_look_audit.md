# FF6 Advance port: GBA look audit (graphics, fonts, windows, cursors, positions, sound)

Goal (user, 2026-12-09): every screen as close to Advance's proportions as the SNES allows
(256x224, SNES palettes and sound chip), screen by screen.

Method: Advance captured in Mesen (GBA 240x160) and the port (SNES 256x224), same state,
side by side at 2x (GBA scaled 2x, SNES 2x; the SNES shows 16 more pixels across and 64
more down, so positions are compared by proportion and by what sits next to what, not by
raw pixels). Captures: build/p8/out/g_* (GBA), out/c_* and out/r_* (port).

Priority: **A** visible in normal play and clearly different; **B** visible but small;
**C** cosmetic or rare.

## 1. Battle

| # | Element | Advance | Port now | Fix | Prio |
|---|---|---|---|---|---|
| B1 | Window wipe (command list <-> spell/item/skill lists) | Opening is instant (one frame the command list, the next the full list, GBA frames 5208->5211). Closing shows one blended frame (old list faded under the command list), then the command list. No text from one window over another | The SNES wipe: for 2-4 frames the old and new windows' text overlap ("Gravity" over LOCKE, "80 MP" in the party window, half-drawn "Dualcast"). The original SNES game does the same | Make the switch instant: hide the text layers during the wipe frames (or skip the wipe), keep the one-frame close if possible | A, fixed 2026-12-11: the window and its text switch in one frame (menu.asm, the two wipe steps loop); closing shows one in-between frame, as Advance's blended frame |
| B2 | MP box beside the spell list: layout | "691/691" (current/max MP), then "MP" and a 3-digit cost ("MP 005") | "640/640", "40 MP", "Needed" on its own line (SNES layout) | GBA layout: current/max, then "MP" label + cost, no "Needed" | B, fixed 2026-12-11: "999/999", bold "MP", the cost "005" on the third row (the Japanese cost code), no "Needed" |
| B3 | MP box beside the spell list: font | Advance's bold compact digit font (the same digits as the party HP numbers), tight spacing | The SNES menu digits, wide and spaced out ("6 4 0 / 6 4 0"), "MP" and "Needed" in the small font | Draw the MP numbers and the cost in the GBA digit font, as the party window's HP | A, fixed 2026-12-11: GBA bold digits (GBA 0x72E078, tools/gba_menu_font.py -> btl_digits.bin) in the battle font codes $b4-$bd and the bg1 MP box tiles; bold M and P too |

| B4 | Party window HP digits | Large bold digits ("5129"), current HP only | Normal menu digits | Same bold digit font as B3 (one shared font, both windows) | A, fixed 2026-12-11: same bold digits; numbers on their own are no longer drawn proportionally (party HP, MP box, item counts, monster count) |
| B5 | Party names in old saves | Mixed case ("Setzer") | Saves started on RC1 or vanilla keep "EDGAR" in capitals (names live in the save) | None in the ROM; new games use Advance names. Optional: convert all-caps default names on load | C, fixed 2026-12-11: on load, a name equal to the default but for case becomes the Advance name (ex/items.asm CharNameCase); typed names kept |

Checked and equal: attack-name window at the top (full width, centred), command list over
the monster list, row/defend pop-ups, party window rows and ATB gauge placement.

## 2. Menus

19 screens compared (pair sheets out/au_m1..7.png, au_menu1..3.png). Layout, order of
windows, labels, item icons and line spacing already match on most screens. Window colour
is not compared: the port uses the lighter blue chosen for RC1.

Checked and equal (no fix): esper and spell lists keep fixed slots with gaps in Advance too
(GBA test with 4 espers: Ramuh slot 1, Shiva slot 6, Golem slot 13), same as the port.

| # | Element | Advance | Port now | Fix | Prio |
|---|---|---|---|---|---|
| M1 | A/B button prompts (Config, Status "Next", Load, item/magic target) | Round button glyphs: (A) Confirm, (B) Back, (A) Next | Plain letters "A Confirm", "B Back", "A Next" | Two 8x8 round A/B glyph tiles in the menu font, used wherever the prompt appears | B, fixed 2026-12-11: Advance's round A/B button glyphs (GBA menu font glyphs $62/$63) as small font codes $d0/$d1 ({btn_a}/{btn_b}): item target, Status Next, Config, Save/Load |
| M2 | Relic screen title | "Relics" in the title box | "Equip" | Title text "Relics" | B, fixed 2026-12-11: "Relics" (GBA menu string 4) in the relic menu's title window |
| M3 | Relic slots spacing | Two "Relic" rows 14 GBA px apart (about 20 SNES px), names beside them | Rows 8 px apart, labels touching | Put the relic rows 2 lines apart (16 px), names on the same rows | B, fixed 2026-12-11: the two Relic rows 2 lines (16 px) apart, names and cursor with them |
| M4 | L / R shoulder icons (Skills, Equip, Relic, Status) | Sit on the top corners of the top windows | At the screen corners, outside the windows; R is cut by the right edge on Equip/Relic | Move the icons onto the top window's corners | B, fixed 2026-12-11: icons on the top windows' corners (bg3 columns 1 and 30, as the Skills menu) on Equip, Relic and Status |
| M5 | Shop: party window | All 14 characters (2 rows of 7), each showing whether they can equip the item | Only the current party (up to 5) | Show the 14-character roster as Advance (sprites fit in 2 rows) | B, already so (checked 2026-12-11: 14 characters, 2 rows of 7); the "heart" was a misread red down arrow: fixed 2026-12-21, see status_log.md) |
| M6 | Shop: quantity screen description | "Cures poison." in a window between quantity and party | The window is there but empty | Print the item description there | A, already shows (checked 2026-12-11, "Mythril fighting claws." on the quantity screen) |
| M7 | Party select: top window | Name, then class under it ("Magitek Elite") | Name with an icon beside it, no class | Name + class lines as Advance | C, already so (checked 2026-12-11: name, class, esper) |
| M8 | Party select: roster | 1 row of 7 sprites, scroll arrow | 2 rows (all 14 shown at once) | Keep (SNES has the room; same information); optional | C, kept (decision in this row) |
| M9 | Teal label text (Strength, Battle Mode, LV/HP/MP...) | Light teal with a soft dark shadow | Same glyphs, but the black shadow on the lighter blue makes them look bold and blurry | Use a dark blue shadow colour for the teal labels instead of black | C, not a difference: Advance uses the same teal (raw $7360) and a black shadow; the softer look in GBA captures is the emulator's GBA screen colour correction |
| M10 | Title screen | White screen, Amano logo "FINAL FANTASY VI" + "ADVANCE" bar, bold New Game / Load Game / Extra under it, "(c)1994,2006,2007 SQUARE ENIX" line | SNES dark title, orange SNES logo, small menu text, "(c)1994 Square / LICENSED BY NINTENDO" | Your call: keep the SNES title, or draw the Advance title (white background, logo, bold menu font, copyright line). The SNES can show it (one 256-colour BG) | B, decided: SNES title kept (user 2026-12-09), Advance behaviour ported (PRESS ANY BUTTON, The Prelude) |
| M11 | Load Game window (from the title) | The file screen opens straight away | A small window with New Game / Load Game / Extra again in the centre of a dark screen before the file list | Check; Advance has no second window | B, already gone (checked 2026-12-11: Load Game fades straight into the file list) |

## 3. Field

| # | Element | Advance | Port now | Fix | Prio |
|---|---|---|---|---|---|
| F1 | Dialogue window | Full width at the top, 3 lines, 12 px lines (28% of the screen height) | Full width with an 8 px margin, 4 lines, 16 px lines (32% of the screen height); same GBA font | Keep: same proportion; the 4th line is needed for SNES line breaks | - |

Checked and equal: GBA dialogue font and speaker prefixes ("Wedge: ..."), dash stride poses
(done earlier), sprites and maps (SNES art kept on purpose; world map keeps the SNES look by
your decision).

## 4. Battle animations

| # | Element | Advance | Port now | Fix | Prio |
|---|---|---|---|---|---|
| A1 | New esper summons (Leviathan, Cactuar, Diabolos, Gilgamesh) | Own summon animations, graphics and sounds | SNES summon animations as stand-ins | Port each animation (graphics + script + sounds) into the SNES battle animation data; a large job, one esper at a time | B |
| A2 | New weapons' fight animation | Advance adds none (reuses SNES ones) | Same | - | - |

## 5. Sound

| # | Element | Advance | Port now | Fix | Prio |
|---|---|---|---|---|---|
| S1 | Music in new areas (den, shrine, Leviathan, Gilgamesh) | Song from Advance's map data and event scripts | Same bytes: map data is copied from the GBA ROM at build, events ported command by command | - | - |
| S2 | Music and sound quality | Advance's GBA sound driver (lower sample rate, re-mixed) | SNES sound driver and samples | Keep SNES (better quality, same songs) | - |
| S3 | Advance's sound tweaks in old events (68 events: inns no longer wait for the lullaby to end + sfx 44, music fades, ambient sound commands) | Present | Not ported (rewrites audit, 2026-12-03: optional polish) | Optional: port the inn and fade changes | C, partly ported 2026-12-11: inns (no waiting for the lullaby, no extra second, the door sfx 44 in the five innkeeper inns) and Shadow's dreams (fades at speed 15, the camera following); the other music/ambient tweaks not ported |
| S4 | Summon sounds of the new espers | Advance's own | SNES stand-ins (see A1) | With A1 | B |

## 6. Bestiary, music player, achievements

The bestiary (553812f) and music player (P8e) were ported screen for screen earlier and
are not re-measured here. The achievements screen is new to the port (Advance has none).
To check in the next pass: the Extra file picker (big SNES file windows "EDGAR ... Empty")
against Advance's picker.

## 7. Names and wording (added 2026-12-09, after the user found "Blzaga")

The first pass compared screenshots for layout and fonts and missed this: names shortened
to the SNES field sizes (tools/gba_short_names.py) must show as the full Advance name
wherever the screen has room, through the full-name table (long_names.bin). Each list
and where it is drawn:

| # | List (shortened) | Where | Before | Now | Prio |
|---|---|---|---|---|---|
| N1 | Spells (20), attacks (67), esper attacks (20), items (63) in the battle attack-name window | Battle, top window | Short for most ("Blzaga", "FreezeDust", "WallChange"): the window computed its lookup key x2 instead of x33 as the table and the field menus | Full ("Blizzaga", "Freezing Dust", "Barrier Change"); checked in the Kaiser fight | A, fixed |
| N2 | Monster special attacks (89: "SharpClaw", "NeedleBrth", "Counteratk"...) | Battle, top window | Always short: left out of the table on purpose and drawn by their own routine | In the table now (389 full names) and looked up before drawing; built, not yet seen in a fight (the test monsters never used their specials) | A, fixed, to verify |
| N3 | Monster names (102) | Battle monster list, bestiary | Full in battle since B4 (214b0ec) | - | checked earlier |
| N4 | Field menus: spells, items, espers, esper bonuses (6), dances (7), commands (2), rare items (3) | Menus | Full through VwfLong (field) | - | checked earlier |
| N5 | Map titles, character names | Field banner, menus | Not shortened lists (Advance names fit) | - | - |

Found 2026-12-11: lore names with digits ("1000Needls", "L.5 Doom") stayed short in the
battle Lore list (a digit ended the piece, so the full-name lookup never saw the whole
name); digits next to letters are now part of the name: "1000 Needles", "Lv. 5 Death".

Names sweep 2026-12-11 (389 shortened names: 81 items, the rest monsters, attacks,
espers, lores):
- Treasure chests ("Obtained ...", field dialogue letter $1a): the SNES short name
  ("Thief'sKnife"). Fixed: ex/dlg_item_ex.asm looks the item up in the full-name table
  (Thief's Knife, Assassin's Dagger, Paladin's Shield, Save the Queen checked).
- Colosseum challenger screen: its text was monospaced (proportional text was off there
  for its vram layout). Fixed: its text is all bg3, so the bg3 tile pool is used
  (VwfColosseum_ext); item, monster and character names and the message now proportional.
- Already full: shop lists, Colosseum item list, battle Rage, Dance and Lore lists, battle
  messages with an item ("Got ...", "Stole ...", BtlBigItem_ext), the top attack window.
- Not used by the game: spell chests (letter $1b), left as they are.

## Summary by priority

- **A (visible in normal play):** all done 2026-12-11 (B1 instant window switch; B3 + B4
  bold battle digits; M6 already showed the description).
- **B:** B2 MP box layout; M1 round A/B prompts; M2 + M3 Relic screen title and spacing;
  M4 L/R icons on the windows; M5 shop shows all 14 characters; M10 title screen (your
  decision); M11 extra window before the file list; A1 + S4 new esper animations and sounds.
- **C:** B5 capitals in old saves; M7 + M8 party select; M9 teal label shadow; S3 inn and
  fade sounds.

## Done after the first pass

- 2026-12-09, user request (SNES title kept): A or Start during the title intro (clouds and lightning, the logo fading, or the cliff pan after it; after the logo the title restarts in the dark) fades
  out, the intro runs to the finished logo while the screen is black (about 2 s), then it
  fades in with the menu (src/ex/title_menu_ex.asm TitleSkip_ext, called from
  cutscene/title.asm TitleLoop). Work build A1F45BDA. Uncommitted.
- User rule (2026-12-09): no SNES font may remain anywhere. B3, B4 and the title's
  copyright lines (M10) are the remaining SNES glyphs found so far.
