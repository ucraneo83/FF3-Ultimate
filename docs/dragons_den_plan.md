# Dragons' Den / Soul Shrine port plan

Port the FF6 Advance (GBA) new areas, and the event hooks that lead to them,
into the SNES `advance` branch. Text scope (user decision 2026-12-02): SNES
text for everything the SNES has; GBA text only for Advance-exclusive content.

## What Advance adds (research, 2026-12-02)

How the GBA works: the field and event engines are the SNES 65816 code,
statically recompiled to Thumb (r6 = direct page, r8 = flags). SNES RAM is at
0x02000000 ($7E0000), and almost all field data stays in SNES format. Advance
extended the engine by editing the 65816 source: new per-map lookup tables
sit inside the recompiled code area. Tools: `D:\ClaudeCode\ff6-advance\build\gba_*.py`.

### Maps
- **16 new maps, `0x19F`–`0x1AE`,** appended to map_prop at GBA `0x6E1880`
  (33 bytes each). Map `0x1AF` is a nearly empty special entry.
- **All reuse SNES assets:** graphics, tilesets, tile properties, palettes,
  BG3 graphics and songs (24, 57 and 75). No new field art to convert.
- **New tilemaps:** 35 layouts, ids 350–384, in SNES LZ format. The pointer
  table is at GBA `0x7FF3FC` (390 entries; the SNES has 350).
- **Map titles:** one new title id (73); the rest reuse existing titles.
- **Entrances:** both entrance pointer tables already have 512 slots. The new
  maps have about 50 long entrances and no short ones.

### Event triggers, NPCs and startup events
Advance's extension tables live in the recompiled code area. Each record holds
a map id plus the SNES record format. Maps `0x19F` and up skip the SNES
pointer tables (the 65816 code checks `cmp #$19F`).

| Table | GBA offset | Record | Total | On new maps | On SNES maps |
|---|---|---|---|---|---|
| Event triggers | `0x303AC` | u16 map, x, y, u24 event, 0 | 328 | 197 | 131 on 54 maps |
| NPCs | `0x30DEE` | 9-byte SNES NPC, then u16 map | 99 | 76 | 23 on 14 maps |
| Startup events | `0x3123A` | u16 map, u24 event, 0 | 73 | 16 | 57 maps (added) |

The SNES startup-event table (GBA copy at `0x710B90`) still gives "no event"
for the new maps. Startup entries don't replace a map's own startup event: at
map load the GBA builds `call <own event>`, `call <each entry>`, `D3 CF FD FE`
in RAM at `$7F:F800` (the SNES builds only the first call, at `$0624`).

### Event script
- **Location and banking:** the GBA script starts at `0x7A0000`. Event bank
  `$FA` = script offset 0, so an address is `(bank - $FA) << 16 | addr`.
- **SNES part:** offsets `0`–`0x2E5xx` hold the SNES script with small shifts.
- **New code:** `0x2E5xx`–`0x490FC`, about 110 KB. It includes new events and
  patched copies of SNES events.
- **SNES space:** the SNES script fills `CA0000`–`CCE5FF`, leaving about
  6.6 KB free in bank CC.

### Dialogue
178 new strings, GBA script-bank ids 3084–3261, appended after the SNES 3084:
- esper rumors and the Excalipoor auction;
- the Dragons' Den puzzles, seals and "dragon slain" messages;
- the Soul Shrine;
- the "Save cleared game data?" prompt.

The SNES dialogue block has about 8 KB free (119,044 / 127,232 bytes used).

### Battles
- **Formation count:** 645 (SNES 576). The 69 new ones are `0x240`–`0x284`;
  61 of them use the new monsters.
- **To examine:** 201 of the 576 SNES formations differ.

### Treasure
The chest pointer table is at GBA `0x62B2BC` (432 words), and the chest data
at `0x62B61C`. The new maps have 26 chests (maps `$1A0`–`$1AE`); three hold
items `$100+` (`$107`, `$10B`, `$10D`), but the SNES chest item id is 1 byte.

### Cleared game
The Soul Shrine uses Advance's "cleared game data" save (dialogue 3259–3260).

## Design for the SNES

1. **Per-map tables in SNES layout.** Extend the per-map tables to `0x1B0`
   maps (triggers, NPCs, map_prop, treasure, battle groups, titles) and merge
   Advance's SNES-map entries into each map's list. Don't copy the GBA's
   linear-scan tables. The startup-event table already has 512 slots. Move
   tables to bank F if bank C4 can't grow; the code reads them with `f:`
   addressing.
2. **Event script.**
   - Placement: new events go in bank F2 and up. Event offsets are relative
     to `CA0000`, and triggers use 24 bits, so that works.
   - NPC limit: NPC events have only 18 bits, which can't reach F2. Add a
     5-byte stub per NPC event in bank CC's free space
     (`B2 <far event> FE`).
3. **GBA→SNES event converter** (the core tool).
   - Parse with SNES command lengths and flag unknown opcodes.
   - Relocate jumps, calls and object-script addresses.
   - Remap dialogue ids (+3084 base), formations, items (`$80` becomes
     `$83 give_item_hi` for `$100+`), espers (`$86` with `$51`–`$54`), maps
     and event bits/switches.
   - Output: assembly in the disassembly's event macro syntax.
4. **Dialogue.** Append the 178 strings (exclusive content, so GBA text,
   "Gil" becomes "GP"). If they don't fit the remaining ~8 KB, move map_title,
   world_mod or rare_item out of bank CD, or use the dialogue second-bank
   mechanism (`DlgBankInc`).
5. **Tilemaps.** Copy the 35 compressed tilemaps byte for byte and grow
   `SubTilemapPtrs` (fixed `$420`). The pointers are far, so the data can go
   in an F bank.
6. **Formations.** Grow BattleProp and BattleMonsters to 645 entries and check
   every formation-id path (event `$4D`, battle groups, colosseum, Veldt).
7. **Treasure.** Add a 9th item bit to chests for items `$100+`; it's the open
   TODO from the item system.
8. **Map title 73.** GBA text, abbreviated to the SNES field.

## Phases (suggested model · effort)

| Phase | Work | Done when | Suggested |
|---|---|---|---|
| P0 | Tools: extension-table extractor; event disassembler/converter; tilemap copier. Survey opcodes, bits and ids used by the new events, and the 201 changed formations | Converter output for map `0x1A0` reads cleanly | Opus · high |
| P1 | Map shells: map_prop `0x19F`–`0x1AE`, 35 tilemaps, title 73, long entrances, debug warp option | All 16 maps load and you can walk between them in the debug ROM | Sonnet · medium |
| P2 | Per-map tables extended; NPCs, triggers and startup events imported with stub events | NPCs and sparkles appear where the GBA shows them | Sonnet · medium |
| P3 ✓ | Events, dialogue, formations, treasure for Dragons' Den | Debug walkthrough: puzzles, the 8 dragons, Kaiser Dragon, chests | Opus · high |
| P4 ✓ | Hooks on SNES maps: Dragons' Den entrance, esper acquisitions (Leviathan, Cactuar, Diabolos, Gilgamesh), Excalipoor auction, item placement | Each new esper and item can be obtained in a normal game | Opus · high |
| P5 ✓ | Soul Shrine and cleared-game save | Soul Shrine reachable from a cleared save; battle chain works | Opus · high |
| P6 ✓ | Regression: vanilla maps unchanged, GBA reference traces | Pixel and trace comparisons pass | Sonnet · medium |

Reference harness: the GBA ROM runs in `~/ff6-test/mesenh`, and
`build/gba_newmap.sh` boots it, ends the opening event and loads any map:

```
MAP=01A0 POS=3D17 bash build/gba_newmap.sh <outdir>
```

It writes screenshots and a ROM read trace (`trace_regions.py`).

## P0 results (2026-12-02)

### Tools (`tools/`, uncommitted)
- **`ff6_event.py`:** command lengths for EVENT, OBJ, WORLD and VEHICLE
  scripts. Checked against all 34,079 event-mode lines of vanilla
  `event_main.asm` (the debug info gives each line's assembled size).
- **`ff6_event_asm.py`:** emits event code in `event_cmd.mac` macro syntax,
  with enum names taken from the debug info.
- **`gba_event_dis.py`:**
  - `--tables` exports the extension tables as JSON.
  - It walks events from those tables and prints a survey.
  - `--asm` writes a macro-syntax listing.
- **`gba_tilemaps.py`:** copies the new compressed tilemaps and diffs the old ones.
- **Round-trip test** (`build/p0_roundtrip.py`): every reachable Advance
  command (27,311 commands, 104,766 bytes) re-assembles byte-exact with ca65
  and the real `event_cmd.mac`.

### Advance's event-engine changes
| Op | Bytes | Meaning | Uses | SNES port |
|---|---|---|---|---|
| `$69` | 5 | `69 ff bb ww ww`: battle with 16-bit formation `w`, background `b` | 113 | new SNES command |
| `$83` | 3 | give item, 16-bit id | 3 | existing `give_item_hi` (id − `$100`) |
| `$E5`/`$E6` | 2 | set/clear extended bit `nn` (`$00`–`$7F`); tested as switch `$4000+nn` | 288 | 16 bytes of saved bits, or remap to unused SNES switches |
| `$66`, `$67` | 1 | cleared-save operations (Soul Shrine save prompt only) | 3 | trace needed (P5) |
| `$68` | 2 | unknown; two scenes on maps `$052`/`$053` | 2 | trace needed (P4) |
| `$BE` | — | case addresses are 20-bit (SNES: 18) | — | SNES handler `and #$03` → `and #$0f` |

Other formats are unchanged:
- **NPC events:** NPCs with byte 4 bit 7 set (11 of them) are special-graphics
  NPCs with no event.
- **World-map scripts:** after a `load_map` to a world map, the script
  continues in world or vehicle mode (25 places). The tools handle both.

### New maps (`$19F`–`$1AE`)
- **Events:** 3,557 commands, self-contained (no calls into SNES events).
- **Dialogue:** ids 3117–3253, plus SNES 0386 and 06D5.
- **Battles:** formations `$26C`–`$27D` via `$69`; esper `$53`.
- **Extended bits:** almost all `$00`–`$6F` are used.

### Battles
- **Changed SNES formations:** all 201 changes are monster positions (bytes
  8–13), re-centred for the GBA screen. Monster ids and properties are
  unchanged. **Don't port.**
- **Event battle groups:** `$A0`–`$D8` (57 slots, empty on the SNES) hold the
  new formations. Copy them.

### Tilemaps
- **New:** 39 tilemaps, ids 350–388 (the new maps use 350–384). The
  GBA SubTilemap base is `0x548446`.
- **Edited by Advance:** existing tilemaps 14 (188 bytes) and 315 (6 bytes).

### Advance's changes to SNES maps
There are 205 extension-table entries on 95 SNES maps
(`build/p0/snesmaps.txt`). Only **28** touch new content:
- the rumors (`$0A9`, `$04A`, `$11C`);
- the Excalipoor auction (`$0C6`, `$0C8`);
- the esper scenes (`$0DE` → `$54`, `$0E4` → `$51`, `$19D`);
- the Dragons' Den entrance (`$074`, `$0E3`);
- the Soul Shrine and cleared save (`$0DF`, `$0E5`, `$0E6`);
- extended-bit setup (`$00B`, `$052`/`$053`).

The other **177** are rewritten copies of vanilla events (15–90% verbatim)
with no new ids. They are Advance's own fixes and adjustments.

## P1 results (map shells, 2026-12-02)

- **Build step:** run `python3 -I tools/gen_advance_maps.py <ff6a.gba>` and
  `python3 -I tools/gba_text_import.py <ff6a.gba> map_title` before `make`.
  The first writes `assets/data/field_ex/` (map properties, long entrances,
  tilemaps 350-388; untracked game data).
- **Moved to bank F1/F2:** event triggers, NPC lists, map properties, long
  entrances and the tilemap pointers. The new tilemap data is there too. The
  segments that stayed behind keep their old addresses.
- **New maps:** `$19F`-`$1AF` have map properties, empty trigger, NPC and
  treasure lists, and no startup event. Title 73 is "DRAGONS' DEN".
- **Debug warp:** `make ROM_VERSION=1 DEBUG=1
  EXTRA_ASMFLAGS="-D DEBUG_WARP=416 -D DEBUG_WARP_X=23 -D DEBUG_WARP_Y=61"`.
- **Tests** (Mesen):
  - maps `$19F`-`$1AE` all load and render;
  - 46 of the 50 new long entrances can be walked through (two are doors);
  - the other 4 sit on impassable tiles: `$1A0` (20,55), `$1A4` (32,4) and
    (55,6), `$1A5` (43,24). New-map events change tiles at those
    coordinates, so they should open once P3 imports them;
  - vanilla tables (properties, entrances, triggers, NPCs, treasure,
    tilemaps, titles, startup events) are byte-identical to the pre-P1 build.
- **Left for later:**
  - random battle groups of the new maps (P3);
  - Advance's long entrance changes on maps `$0E5`/`$0E6` and short entrance
    changes on `$07D`/`$07E` (P4).

## P2 results (triggers and NPCs, 2026-12-02)

- `tools/gen_advance_maps.py` now also writes the new maps' 198 event triggers
  and 77 NPCs. Every event is a stub (`EventReturn`); positions, NPC graphics
  and switches are the GBA's. NPCs and sparkles show up in Mesen.
- Startup events of the new maps stay empty until P3.
- Advance's entries on SNES maps were **not** imported: stub events there would
  change the original game. They move to P4, with their real events.
- Vanilla tables are still byte-identical.
- **Demo build (unfinished):** `-D DEMO=1` plus `tools/demo_patch.py`; build
  script `build/p1/build_demo.sh`. Testing was stopped part way. Formation
  `$284` (monster `$1A6`) crashed in a demo battle: **to investigate**.

## P3 results (Dragons' Den events, 2026-12-03)

### Build
- `tools/gen_advance_events.py` (called by `gen_advance_maps.py`) converts
  the new maps' events and writes, all into `assets/data/field_ex/`
  (untracked):
  - `event_ex.asm`: 3,578 commands;
  - 198 triggers, 77 NPCs and 16 startup events, now pointing at real events;
  - 69 formations, 26 chests and 11 random battle groups.
- Dialogue: `assets/text_ex/dlg.en.txt` holds placeholders for ids
  3084–3261. `gba_text_import.py <gba> map_title dlg` fills them with the
  GBA text. Id 3251 is not a line of dialogue but the GBA engine's icon table:
  its text codes `$244`-`$260` (dash, control pad, arrows, buttons, quotes,
  note) draw that character of 3251, so it keeps its placeholder. The importer
  converts the codes itself. New lines that name a GBA control are reworded for
  the SNES pad (`DLG_SNES_CONTROLS`: 3129, Select -> Y Button).
- Debug warp: use `DEBUG_WARP_Y=60`. Y=61 is the den's exit tile, where
  Terra is hidden.

### Engine changes
- **Event bank:** new events sit in segment `event_ex`, bank F3
  (`F30000`–`F32AA9`).
  - Event pointers are 18 bits: NPC events, `$BE` case and the timer.
  - `EventBank18` maps bank bits `3` to F3, so no stubs are needed.
  - The `_faraddr18` macro in `event_cmd.mac` emits those pointers.
- **Extended bits (option A):** 16 saved bytes at `XBIT_EX` (SAVE_EX + `$40`).
  - Real `$E5`/`$E6` commands set and clear them.
  - Switch tests `$4000+nn` read them.
- **Command `$69`:** battle with a 16-bit formation (`battle_ex` macro).
- **Formations:** BattleProp and BattleMonsters moved to bank F3 and grew to
  645. The old CF space is reserved.
- **Chests:** treasure tables now cover maps `$19F`–`$1AF`. Switch-word bit
  `$0400` is the 9th item bit, which gives items `$100+` via `InvAddItem_ext`.
- **Random battles:** groups `$F0`–`$FA` and the new maps' group ids.

### Bugs fixed on the way
- **Ext helpers must return with B = 0.** `IncEventPtr*` adds the 16-bit
  accumulator to the event PC, so a nonzero B corrupted the PC (crash
  at `$000003`).
- **Vanilla bug in `ObjCmd_d0` (show object):** for an object already
  visible, the handler popped Y without pushing it first. On the den maps
  this crashed through a bad `rts`.
- **Colosseum check:** formations ≥ `$23E` were all treated as colosseum
  battles (solo party, no monsters). The check is now `$23E`–`$23F` only.
  This also explains the demo's `$284` "crash".

### Test (Mesen sweep, `build/p3/sweep.py`)
Each of the 140 distinct events (triggers, NPCs, startup) runs once on its
map. A pad press every 16 frames picks the first choice.

| Result | Count | Notes |
|---|---|---|
| done | 123 | |
| battle | 15 | the 8 dragons, Kaiser Dragon and 6 den bosses (`$26C`–`$270`, `$274`–`$27D`); all show their monsters and the full party |
| hang | 2 | see below |
| crash | 0 | |

The two hangs are expected:
- **`Ev_310e0`** (map `$1AC`, trigger 9,8) loads SNES map `$0C7` and scripts
  NPCs that Advance added there. It needs P4.
- **`Ev_32bb7`** (Cactuar magicite) ends with a world-map load, which the
  harness doesn't follow.

**Not tested:** puzzle sequencing across events (switch order, seals), what
happens after a battle, and a real play-through. These are play-test items.

## P4 results (original maps, 2026-12-03)

Scope: only Advance's new-content entries (the recommended option; the 177
rewritten vanilla events are not ported).

### What's ported
`SNES_EX_MAPS` in `tools/gen_advance_events.py` lists 12 maps:

| Map | What |
|---|---|
| `$0A9`, `$04A`, `$11C` | esper rumors (Leviathan, Cactuar hunter) |
| `$0C6`, `$0C8` | Excalipoor auction (gives item `$10E`) |
| `$0DE`, `$19D` | Gilgamesh: battle `$27E`, then his scene; esper `$54` |
| `$0E4` | Leviathan: battle `$280`; esper `$51` |
| `$074`, `$0E3` | Dragons' Den entrance (3-party menu, then map `$19F`) |
| `$00B` | resets the den's extended bits |
| `$0C7` | the hidden NPC that the den's ending scene uses |

- **Triggers and NPCs** are appended to each map's own list through
  `snes_trigger_XXX.inc` / `snes_npc_XXX.inc`. A GBA dump of map `$0A9`
  confirmed it puts its NPCs after the map's own, so NPC numbers in events
  match. None of the 12 maps has a trigger on a vanilla trigger's tile (the
  generator checks).
- **Startup events:** `MapInitEx_XXX` calls the map's own startup event, then
  Advance's, as the GBA does. The own event is taken from the vanilla table
  and checked against the GBA's copy.
- **Left out:**
  - `$052`/`$053`: Advance's rewrite of the Celes prison scene (uses `$68`),
    so it belongs with the 177.
  - `$0DF`, `$0E5`, `$0E6`: Soul Shrine (P5).

### Tests
- **Sweep:** 164 events (den + original maps): 145 finish, 17 reach a
  battle, 0 crashes. The 2 hangs are test limits: the three-party menu (A
  presses open a Status screen) and a world-map ending.
- **Den entrance:** run from just after the party menu with 3 parties set by
  `char_party`. All three parties land on map `$19F`.
- **Espers:** with the battle won (the test kills the monsters), Gilgamesh's
  scene ends on map `$19D` and Leviathan's on map `$0BB`.
- **Den ending:** the event that loads map `$0C7` (Ev_310e0) now finishes.
- **Vanilla tables:** only the intended maps changed: triggers on 4, NPCs on
  8, startup events on 11, plus the new maps.
- **Not tested:** whether each scene triggers in the right story state of a
  real game. That needs a play-through or a save.

### New items
Sources of the 15 new items (checked 2026-12-03):
- Excalipoor: the auction event.
- Stardust Rod, Dueling Mask, Bone Wrist: den chests (P3).
- The other 11: **formation prizes**. Monster drop/steal fields are 1 byte, so
  Advance uses code instead: after a victory (not colosseum), after the lore,
  dance and cursed shield messages, it looks the formation up in a table at GBA
  `0x0967E4` (formation word, item word, formation 0 ends; read by `0x08096814`)
  and gives the item with "Got <item> x 1", every time. The 8 dragon
  formations are the Dragons' Den dragons, fought again in the last Soul
  Shrine set. `$271`-`$273` are only in the shrine, as the 1/4 second choice
  of event battle groups 211, 209 and 216.

| Formation | Prize | Formation | Prize |
|---|---|---|---|
| `$271` Flan Princesses | Oborozuki | `$278` Skull Dragon | Scorpion Tail |
| `$272` Plague | Angel Brush | `$279` Storm Dragon | Longinus |
| `$273` Neslugs | Gungnir | `$27A` Earth Dragon | Godhand |
| `$275` Red Dragon | Apocalypse | `$27B` Holy Dragon | Zanmato |
| `$276` Blue Dragon | Save the Queen | `$27C` Ice Dragon | Final Trump |
| `$277` Gold Dragon | Zwill Blade | | |

Port: `src/ex/reward_ex.asm`, hook in `battle/win.asm`;
`gen_advance_events.py` copies the table to `battle_ex/formation_reward.bin`.
The message's 9th item bit uses `$020D` = `$A5`, cleared after the message.
Tested on the debug ROM: `$271`, `$275` (once and twice, quantity 2) and
`$274` (no prize). Test note: `ferry.lua`'s `WIN` also marks empty monster
slots dead, which adds random drops; kill only slots with a monster id.

Full Soul Shrine run (2026-12-03, debug ROM, the 10 set scripts called in
order, monsters auto-killed): 128 of 128 battles won, xbits `$76`-`$7F` set,
the 8 dragon weapons and Gungnir (`$273` rolled) each in the inventory once.
`$271` and `$272` did not roll and were tested as single battles. Not covered:
starting each set by talking to the NPC (only sets 1 and 2 were, in P5) and
losing.

## P5 findings: how Advance enters its new maps (2026-12-03)

Found by tracing the GBA game in Mesen with a cleared save (the user's), then
reading the recompiled code. No event script or entrance table loads these
maps: all entries are engine hooks. Each hook sets `$F4` = map, `$1F69` = map,
`$F1` = `$80`, `$19` = `$FF` and points the vehicle script at `$FA:0000`
(`$FF`, end), so the world module exits to the field. The field then forces
the arrival position (GBA `0x0802D8xx`, after the world→field return).

Advance's extended bits are stored at GBA RAM `0x02039250` (bit n = xbit n),
written by event ops `$E5`/`$E6`.

| Map | Trigger | GBA code | Arrival |
|---|---|---|---|
| `$0E3` den entrance | Land the airship in the WoR at tiles x 49–53, y 5–10, with switch `$1E4` set (the stone tablet after the eight dragons, event `2EA66`, called by event command `$86` give esper when the esper is Crusader, `0x0800B70C`) | `LandAirship` `0x080449E0` | (15,8) |
| `$0E5` Soul Shrine island | Land at tiles x 229–233, y 132–137 with xbit `$08` set | `0x08044AD8` | (12,8) |
| `$0E4` Leviathan | Ferry ride (world script): switch `$0CD` set, xbit `$64` clear, ship at tile (113,80). Passing (124,76) sets xbit `$65` | `0x0804AC26` | (14,16) |
| `$0DE` Gilgamesh | Colosseum (event `$9A`): wager item `$10E` (Excalipoor). Sets `$11FA`=`$E0`, `$58`=0, `$1F64`=`$0DE`, `$1FC0/1`=(8,8); the script then runs the normal colosseum battle (Tomb Thumb `$9E`, hidden prize Merit Award `$DA`, wager lost), win or lose, and the map load lands on the Gilgamesh trigger | `0x0800C592` | (8,8), `$1EBD` bit 6 set |
| `$1AF` Cactuar scene | World random battle: xbit `$61` clear, kill counter `0x02039800+$98` ≥ 10, at tile (63,192) → formation `$27F` (Gigantuar); after the battle the vehicle code loads `$1AF` | `0x08035708`, `0x0804AE78` | (8,8) |

Also: the main menu is disabled on `$0DE`, `$0DF`, `$1AF` (`0x0801D4F4`).
`LandAirship` has a second copy at `0x08049Dxx` (same zones).

**SNES work this needs (P5):**
- ~~map_prop for `$0DE`–`$0E6`~~, ~~`LandAirship` zones for `$0E3`/`$0E5`~~,
  ~~the ferry ride check for `$0E4`~~, ~~arrival positions~~: done;
- ~~the Colosseum~~, ~~the kill counter and the Gigantuar encounter~~, ~~the
  menu lock~~, ~~the Crusader tablet~~, ~~the Soul Shrine~~, ~~the cleared-game
  save~~: done (see below).

### Colosseum (done, tested on the SNES debug ROM)

Advance's table (GBA `0x62A618`) has 271 entries: `$00`–`$FF` are the SNES
ones, `$100`–`$10E` are new. Byte 1 (always `$40` on the SNES) holds the
prize's 9th bit (bit 0) and the monster's (bit 4). The 15 entries are copied
at build time (`gen_advance_maps.py` → `field_ex/colosseum_prop_ex.bin`,
`ColosseumPropEx` in bank F0: the SNES table can't grow in place).

| Wager | Opponent | Prize |
|---|---|---|
| Apocalypse `$100` | Doom Drgn | Save the Queen `$106` |
| Zwill `$101` | Pug | Oborozuki `$103` |
| Zanmato `$102` | Retainer | Godhand `$105` |
| Oborozuki `$103` | Outsider | Zwill `$101` |
| Longinus `$104` | Prometheus `$105` | Gungnir `$10A` |
| Godhand `$105` | GtBehemoth | Zanmato `$102` |
| Save the Queen `$106` | Brachosaur | Apocalypse `$100` |
| Stardust Rod `$107` | Dark Force | Angel Brush `$108` |
| Angel Brush `$108` | Scullion | Stardust Rod `$107` |
| Final Trump `$109` | Veteran | Scorpion Tail `$10C` |
| Gungnir `$10A` | Steroidite | Longinus `$104` |
| Dueling Mask `$10B` | Didalos | Bone Wrist `$10D` |
| Scorpion Tail `$10C` | Vectagoyle | Final Trump `$109` |
| Bone Wrist `$10D` | Dueller | Dueling Mask `$10B` |
| Excalipoor `$10E` | Tomb Thumb | Merit Award (hidden) → Gilgamesh |

9th bits in RAM: `$020A` wager, `$020B` prize, `$020C` monster, `$020D` prize
in the victory message (`ex/colosseum_ex.asm`). Hooks: menu (item select,
LoadColosseumProp, names, monster gfx/name, Striker check), battle (monster
load in `init_2`, prize in `win`, wager removal in `battle_end` incl. clearing
the slot's 9th bit), battle message item name, loot matching (`LootMatch_ext`
now compares the 9th bit), event `$9A` (Excalipoor).
`MonsterAlign` has 256 entries, so monsters `$100+` (Prometheus) use GROUND
in the preview.

Tests (debug ROM, warp to `$19D`): Excalipoor → Tomb Thumb → Merit Award,
`$0DE`, Gilgamesh `$27E`, esper, xbits `$73`/`$74`, back to `$19D`;
Longinus → Prometheus preview and battle, "Got Gungnir ×1", Gungnir `$10A`
in its own slot; Striker (vanilla) unchanged.

### Cactuar (done, tested on the SNES debug ROM)

Advance (GBA `0x35708`, `0x4AE78`, kill counting `0xF4B90` called from the
start of the victory routine `0x95EFC`):
- Every won battle counts each monster slot whose status 1 has `$C2`
  (wound/petrify/zombie) in a per-monster table (`0x02039800`, words, max
  `$7FFF`). Only Cactrot (`$4C`) and Gigantuar (`$1A1`) are read.
- World random-battle check, before the random roll: xbit `$61` clear,
  Cactrot kills ≥ 10, tile (63,192) → formation `$27F`. No map check in
  Advance; the SNES port checks the World of Ruin (the desert by Maranda).
- After a world battle: if the formation was `$27F` and a Gigantuar was
  killed, load `$1AF` (8,8) like a world entrance. Then, if Cactrot kills ≥
  10, set xbit `$62`.
- `$1AF`'s trigger at (8,8) (`Ev_32bb7`) gives Cactuar, sets xbit `$61` and
  returns to (63,192).

SNES (`ex/cactuar_ex.asm`): counters at `SAVE_EX_LIVE+$50` (Cactrot) and
`+$52` (Gigantuar), saved with the slot. Hooks: `KillCountEx_ext` after
`_c24903` in `WinBattle`; `CheckBattleWorldEx_ext` replaces the
`CheckBattleWorld_ext` call in `world/move.asm`; `WorldBattleEndEx_ext`
before `ReloadMap` in the world main loop sets the world script
`$11FD`–`$11FF` (as the Gogo zone-eater case does) to `CactuarScene`
(`load_map $1AF`).

Tests (debug ROM, event `load_map $001 (63,191)`, walk down, monsters
auto-killed): 10 kills → `$27F` → Gigantuar count 1 → `$1AF` → "Obtained
Cactuar magicite!" (esper bit `$1A6C` bit 4) → xbits `$61`/`$62` → back on
(63,192), no re-encounter. 9 kills → normal random battle. xbit `$61` set →
normal random battle. Not tested: fleeing Gigantuar; a real Cactrot count
(the same loop as Gigantuar's).

### Menu lock (done, tested)

Advance (`0x0801D4F4`) disables the main menu on `$0DE`, `$0DF` and `$1AF`
(the first map of `$1F64`, so it also covers `$0DE` = Gilgamesh). SNES:
`MenuLockEx_ext` (`ex/event_ex.asm`) replaces the `$1EB8` bit 2 check in
`CheckMenu` (`field/menu.asm`). Test: X opens the menu on `$19D`, not on
`$0DE` or `$1AF`.

### Crusader tablet: switch `$1E4` (done, tested)

The airship lands at the Dragons' Den only with switch `$1E4` set. Advance
sets it in event `2EA66` (tablet text `DLG_3238`–`DLG_3241`, then
`set_switch $01E4`), which no map table points to: the GBA's event command
`$86` (give esper, handler `0x0800B70C`, table `0x08005208` = commands
`$35`–`$FF`) calls it after setting the esper bit when the esper is Crusader
(`$0F`). Crusader is the reward for the eight dragons.

SNES: `tools/gen_advance_events.py` walks `CODE_EVENTS` (`2EA66`) and labels
it; `event_main.asm` exports it as `CrusaderTablet`; `EventCmd_86` calls it
(like `call`, return to pc + 2) when the esper is `$0F` and switch `$1E4` is
clear. The debug start event (`_cc2048`, gives every esper) sets `$1E4` first
so it does not show the tablet. Test (debug ROM, `$1EBC` poked to 0, script
`86 45 FE`): the four tablet lines, then `$1EBC` = `$10`.

### Soul Shrine (done, tested)

- **Maps:** `$0DF`, `$0E5`, `$0E6` get their GBA triggers, NPCs and startup
  events (`snes_trigger_XXX.inc`, `snes_npc_XXX.inc`, `MapInitEx_XXX`, from
  the same generator as P4's maps).
- **Entrances:** `gen_advance_maps.py` `long_entrance()` also takes the GBA
  long entrances of SNES maps `$0DE`–`$0E6` whose SNES list is empty:
  `$0E5` (7,7) → `$0E6` (10,13) and back (10,14) → `$0E5` (7,8). The short
  entrances do not differ.
- **Island:** landing at WoR tiles x 229–233, y 132–137 loads `$0E5` (12,8)
  when xbit `$08` (Kaiser Dragon beaten) is set. Its door (`Ev_2ef66`) needs
  `$08` and `$5E` (cleared game data); otherwise "The entrance is blocked by
  an unseen force."
- **Event battle groups:** the shrine fights groups `$A0`–`$D8`, empty on the
  SNES. The generator writes them (GBA table `0x7FF88E`, 4 bytes each) to
  `field_ex/event_battle_group_ex.bin`, and `data/battle_group.asm` splices
  them into `EventBattleGroup`.
- **Tests:** with `$2041`=`$01`, `$204B`=`$40` (xbits `$08`, `$5E`) the door
  opens to `$0E6`. The NPC (`Ev_32dc8`) → set 1 (`Ev_32fca`): the 20 battles
  (`$019` … `189`, event groups and 16-bit formations) run in order with
  monsters auto-killed, then xbit `$76` is set and the party is back on `$0E6`
  (`Ev_32fbf`). Talking to the NPC again starts set 2 (`$09F`, `$0A4`, …),
  which needs xbit `$76`. Not tested: all 128 battles, losing (`Ev_31362`).

### Cleared-game save (done, tested)

Advance does not loop on "the end": a button press fades out and the game
loads `$0DF` (7,32) (GBA `0x0800F8B2`, the tail of event command `$BB`:
`$84`=1, `$58`=0, `$1F64`=`$DF`, `$1FC0/1`=(7,32), `$11FA`=`$E0`). The
trigger there asks "Save cleared game data?"; Yes runs event command `$67`
(save screen), then `$66` (title screen). The saved slot is on `$0DF` with
xbit `$5E` set, which opens the Soul Shrine door.

SNES:
- `ex/ending_ex.asm`: `TheEndEx_ext` copies `$0000`–`$1FFF` to `$7FE000`
  ("the end" uses `$0500`–`$1Bxx` and clears the item quantities at
  `$1A00`), runs `TheEnd_ext`, then restores it. `TheEndExitEx_ext`, called
  each frame by the old infinite loop in `cutscene/the_end.asm`, waits for
  a new button press, fades out over 16 frames and returns.
- `EventCmd_bb`: movie, "the end", then the map load above.
- `EventCmd_66`: `jmp Reset`. `EventCmd_67`: opens the main menu with
  `$020E` = 1; `FieldMenu` (`menu/menu_common.asm`) then goes straight to
  the save screen and closes the menu after saving or on cancel.
- Test (debug ROM, ferry harness with `APUFAKE=1` to fake the ending song's
  sync bytes): "THE END" → A → fade → `$0DF` (7,32) → Yes → save screen →
  slot 1 saved → title. SRAM slot 1: map `$0DF`, xbit `$5E` set. Not tested:
  the real ending with the real song; loading that save from the title.

### Test harness changes (`build/p5/ferry.lua`)

`BTN`, `BTN2`/`PRESS2` (another button from a frame on), `LOGW` (work RAM
each step), `APUFAKE`, `TIMEOUT` (default 600 s). Battles are detected by
the CPU bank (`$C1`/`$C2`) at the end of each frame; an exec callback on bank
`$C1` was too slow. It runs about 4 fps with battles: a full shrine set
needs about an hour.

## P6 results: regression against the original game (2026-12-03)

Scripts: `build/p6/` (`symdiff.py`, `segdiff.py`, `data.py`, `data2.py`,
`gbacheck.py`, `sweep.lua` + `sw2.sh`, `sweep2.py` + `cmp2.py`).

**Baseline.** A fresh `git archive` of `main` + `make rip` + the first build
is byte-identical to the 1.1 ROM (CRC32 `C0FA0464`). The ripped data keeps the
original compressed streams in `build/`; after `rm -rf build` the build
recompresses them and no longer matches (`~/ff6-main` is in that state, so do
not use it as a baseline).

**Data, record by record** (original vs advance): tilemaps, map titles, short
entrances, treasure, formations, names, graphics, text: equal. Differences,
all intended: map properties (`$0DE`, `$0DF`, `$0E3`-`$0E6`), appended
triggers / NPCs / long entrances (the original entries stay first), startup
events of the hooked maps, Advance's data tweaks (53 monsters, 4 spells, 4
items, 1 character, 2 AI scripts), random battle groups `$F0`-`$FA`, event
groups `$A0`-`$D8`, the esper bonus name typo fix. The `menu_data` and
`ending_anim2` byte differences are all moved pointers.

**Two bugs found and fixed:**
- Dried Meat's description ran into the first new item's (`#fix` in
  `text_ex/item_desc.en.txt` restores its terminator).
- Five dialogue lines showed a closing quote as two apostrophes (a dte pair
  such as `n'` took its first half; `tools/encode_text.py`).

**All 415 original maps**, loaded from one savestate in both ROMs (new game,
headless Mesen): 297 pixel-identical at the same frame, 106 more identical one
frame earlier or later. The rest: `$0DE`, `$0E3`-`$0E6`, `$19D` (changed on
purpose), and `$08D`, `$164`, `$169`, `$16B`, `$185`, whose animated layers
differ between two runs of the same ROM. `$7F2000` buffer differences on
`$076`, `$08A`-`$08F` are unused leftover memory (they differ run to run).

**New maps vs the GBA ROM:** map properties (17 new + 6), tilemaps 350-388,
long entrances, 198 trigger positions and 77 NPC records: equal.

**Not covered:** battles, menus and story events of the original game were not
compared run against run; Advance's maps were not compared pixel by pixel with
the GBA (different screen size).

## Open questions

- **The 177 rewritten vanilla events** (and `$052`/`$053`): not ported.
  Audited in `advance_rewrites_audit.md`: no new content depends on them.
- ~~Event battle groups `$A0`–`$D8`~~: done in P5 (Soul Shrine).
- ~~Extended bits~~: option A (16 saved bytes, real `$E5`/`$E6`), done in P3.
- ~~The 201 changed SNES formations~~: positions only, not ported.
