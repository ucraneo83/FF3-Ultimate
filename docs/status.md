# FF6 Advance port: status (2026-12-31, build 30)

Branch `advance`; `main` stays the vanilla disassembly.
The port is Final Fantasy III (USA) 1.1 on the SNES with the content and look of
Final Fantasy VI Advance (USA, GBA), plus the PlayStation movies through MSU-1.

The day-by-day log up to 2026-12-07 is in `docs/status_log.md`; later work is in the
git log and the documents listed at the end.

## Build 30

| | |
|---|---|
| Commit | `ee2eb6b` (ROM code; later commits are docs only) |
| ROM | `ff6-en.sfc`, 4 MB, CRC32 `BEE4A00E`; debug ROM `09A2F2C5` |
| Built from | the work tree; a fresh clone built with the commands below gives the same bytes (`tools/fresh_check.sh`) |
| Checks | `make check`: 66 emulator checks, 297 achievement tests, 12 battle rules and every choice prompt, all pass |

## Building

From a fresh clone (the ROMs are never committed; everything Advance-derived is
generated at build time and stays untracked):

    cp <FF3us 1.1 ROM> vanilla/ff3us-1.1.sfc
    cp <Final Fantasy VI 1.0 (J) ROM> vanilla/ff6-jp-1.0.sfc     # the title's "VI" logo
    make rip
    tools/build_gba.sh <your Final Fantasy VI Advance (U).gba>
    make ROM_VERSION=1
    make check            # optional, about 20 minutes; needs the Mesen test harness

`make rip` keeps Square's original compressed streams in `build/en`; never wipe that
folder (recompressing changes the ROM's CRC, not its contents).

## What the port has

| Area | State |
|---|---|
| Base | 4 MB ROM; 16-bit item ids; debug build (`make DEBUG=1`) and test harness |
| Movies | PSX opening and ending through MSU-1 (the opera clip is a trailer, left out) |
| Story content | Dragons' Den (16 maps, eight dragons, Kaiser Dragon, chests, puzzles), Soul Shrine (all sets, prizes, loss scene), Leviathan and Gilgamesh scenes, Excalipoor auction, airship landings, Cactuar and Gigantuar, 15 new Colosseum entries, "the end" saves cleared-game data |
| Espers | Leviathan, Cactuar, Diabolos, Gilgamesh, each with Advance's own summon animation and attacks (Cactuar's 10,000 Needles, Gilgamesh's four attacks and odds) |
| Spells | Flood, Gravija, Valor with Advance's own animations |
| Items and monsters | the 15 new items (formation prizes and den chests), 39 new monsters with stats, AI, graphics and dialogue |
| Data | every original data table compared with Advance and its changes ported (`docs/advance_data_diff.md`); every Advance addition traced to its source and its bytes checked (`docs/content_matrix.md`) |
| Battle engine | Advance's battle code compared line by line with the SNES code, then both run on the same random battles (all routines, attack effects, monster scripts and items); its fixes ported (`docs/advance_engine_diff.md`): magic damage past 65,535, Imp-immune Rippler, Trance during Stop, Sky after KO, Frozen and fire, Doom on undead, Banon's chocobo sprite; plus the evade and Vanish/Doom fixes |
| Text | the whole GBA script (dialogue, battle text, names, descriptions, menus), imported at build; full names everywhere, shortened only where the SNES battle windows need it |
| Fonts | every SNES font replaced by the GBA fonts, drawn proportionally in menus and battle |
| Menus | Advance's layouts: main menu, items, skills, equip, relics, status, save and load, shops, party select, Config (two pages, colour screens), bestiary, music player, achievements (27, per save) |
| Title | PRESS ANY BUTTON, New Game / Load Game / Extra on a still black screen with The Prelude; any button during the intro fades straight to the menu |
| Field | dialogue portraits (Advance art, every page), dash and auto-dash, Advance's speed caps, inns and dreams as Advance, field backdrop colour |
| Battle look | bold digits, MP box, monster counts, full attack names, instant window switch |

## Kept as on the SNES (decisions)

- World map look (no GBA brightening, SNES minimap).
- Scenes Advance cut for censorship (Celes's beating).
- Formation positions (Advance moves monsters a few pixels for its screen).
- The SNES title look (only the menu and its behaviour follow Advance).
- Advance's retimed or redrawn spell animations, its Cure/Curaga sound numbers and its
  flash reduction (decided 2026-12-16).
- Menu and dialogue windows in the SNES blue (Advance's darker menus are one switch away).
- Advance's 177 rewritten original events: not ported; no new content depends on them.
- Ending: staff roll unchanged; the cast names are the Advance names already.

## Known gaps

- Quicksave is not in the port: Achievements stands in its place in the main menu.
- Achievement 21 (all Magicite) is lost in a save where the Ragnarok sword is taken instead of
  the Magicite. Odin or Raiden counts as one: the Ancient Castle turns the one into the other.
- New weapons reuse a similar SNES weapon's fight animation (Advance adds none either).
- Bestiary: Advance's per-monster picture offsets are not used.

## Tested

Scripted runs in the Mesen core (details in `release/TESTING.md`): menus, shops,
Gogo, Config, the save-only menu, Cactuar and Gigantuar, party select, the den bosses
and all 20 new formations, the Soul Shrine (full set and Kaiser, prizes 11/11), Kefka's
Tower entry and boss battles, the final battle and ending, Phoenix Cave, every field
event once, the new game up to Doma, summon and spell animations against Advance, the
title, old saves (RC1 and three SNES saves from another emulator) loading.

All 27 achievements unlock in play (scripted, Snes9x core): 17 in the playthrough, ten from a
save set just short of the condition with the last step played; `test/achievements.py` tests the
rules. Until build 23 number 21, and with it the Master, could not be earned in a real game (the
rule wanted Odin and Raiden at once, and the scripted save had both); found by an independent
audit, fixed in build 24 and seen again with a save as a real game leaves it.

The 69 new formations were fought to the end by script: the monsters act by their own AI, the
party (kept alive) wins, back to the field. Eight very evasive ones had their dodging switched
off for it; the Red Dragon, which cannot be hurt until it ends itself, was beaten in an earlier test.

Both sides of the two story forks were played by script (some test aids used): Cid dies or lives;
Shadow is waited for or left behind (then Relm lies in the cave on the Veldt, sleeps in Thamasa
and rejoins at Owzer's house in Jidoor). The event logic of the other forks is checked against the
original game, and every choice prompt by `make check`.

## Not tested yet

- A full play-through in story order (the user's play-through).
- Real hardware (FXPak).
- Music player songs by ear.

## Documents

| File | What |
|---|---|
| `release/TESTING.md` (outside the repository) | test list, known bugs, ROM history |
| `docs/advance_data_diff.md` | every original table against Advance |
| `docs/advance_engine_diff.md` | battle code against Advance, fixes ported |
| `docs/content_matrix.md` | every Advance addition: data, source, test evidence |
| `docs/advance_rewrites_audit.md` | Advance's rewritten events |
| `docs/gba_look_audit.md` | screens compared with Advance |
| `docs/dragons_den_plan.md`, `docs/bestiary_music_plan.md`, `docs/script_import_plan.md`, `docs/menu_port_audit.md`, `docs/spells_ex_plan.md`, `docs/items16_plan.md`, `docs/battle_vwf_plan.md` | design notes per area |
| `docs/status_log.md` | the day-by-day log up to 2026-12-07 |
