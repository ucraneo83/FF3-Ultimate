# Advance's changes to the original data tables (step 2, 2026-12-16)

Tool: `tools/gba_data_diff.py <ff6 advance.gba>` compares every labelled data table of
the untouched `main` build with Advance's copy, and checks for each difference whether
the port already has Advance's value. Its raw output (`build/advance_data_diff.txt`) holds
GBA bytes and is not committed; this document only describes the results.

Totals: 1581 tables. 141 identical, 62 with differences, 6 blank, 1372 not found
byte for byte. The "not found" ones are explained in section 3.

## 1. Differences that are real content changes

| Table | What Advance changed | Port today | Recommendation |
|---|---|---|---|
| Items, magic, characters, monsters (stats) | 62 byte changes (Vanish immunity on 49 bosses, Raise/Arise, Imp/Dezone, Atma Weapon, Heal Rod, Merit Award, Echo Screen...) | ported | done |
| Kefka's AI at the esper gate | one attack | ported | done |
| Battle groups (random, event, map) | the den and Soul Shrine groups | ported | done |
| Long entrances, map properties $0DE-$0E6, new maps | new content | ported | done |
| Map properties: Vector $0F2 and its inn, shops and pub $0F5-$0F9 | **Warp is no longer allowed there** (flag bit) | ported 2026-12-16 (patch list; tested: $0521 has no Warp bit on $0F2) | done |
| Short entrances $1B5 and $1B9 (maps $045/$046 to $07E/$07D) | one doorway moved one tile left: the door on $046 (18,39) -> (17,39) and the arrival from $045 (18,38) -> (17,38); the tiles are the same in both games | ported 2026-12-16 (not walked in a test: entrances stay inactive in the harness's injected map loads) | done |
| Map properties: Doma Castle $0D2 | palette animation removed | SNES | keep SNES: $0D2 is only loaded by the ending (events in GameEnding), part of Advance's rewritten ending; the two Doma Castle maps of the story ($078, $11D) keep the animation in Advance too |
| Map properties: Ebot's Rock $195 | background layer 3 graphics, animation and colour math changed | SNES | keep SNES: Advance swaps the SNES colour-math effect for an animated layer (display adaptation) |
| Map properties: Scenario Selection $009 | scroll limit 2 rows smaller | SNES | keep SNES (fits Advance's shorter screen) |
| Monster vertical alignment: Behemoth (undead) $7F, Great Behemoth $E0, Borras $F2 | a new 6th alignment value | SNES | keep SNES (shorter screen; same as formation positions) |
| Formation monster positions (201 formations) | moved a few pixels | SNES | keep SNES (your decision) |
| Character victory "spin" animation (battle event) | the last frame of the spin is the standing pose instead of a blank frame, and the script ends there | SNES | keep SNES: seen on Advance (a won battle), the victory pose loop afterwards is the same; Advance's ending of the script would stop that loop on the SNES engine |
| Magic $36-$38 | Flood, Gravija, Valor | ported (own table, ids shared with the summons) | done |
| MP per level | Japanese table | ported | done |

## 2. Differences that are not content changes

- **Event addresses moved by -10 bytes:** all 1,936 NPC differences and all 1,139 event
  trigger differences are the same shift (Advance's event script starts 10 bytes earlier in
  that range). No NPC or trigger moved, and no NPC changed sprite, position or behaviour.
- **Free space:** 8 tables end in SNES $FF padding where Advance stores its next table
  (map colour math, overlays, battle character palette 7, world sine table, world mod data).
- **Pointer tables:** map graphics, tile properties, sub-tilemaps, battle backgrounds,
  ending menu sprites: they point into data Advance placed elsewhere.
- **World map tilemap 3:** only its 2-byte size header differs.
- **Event script:** Advance's 177 rewritten original events (not ported, decided 2026-12-03;
  the only censorship is the Celes punch) plus the address shifts above.
- **World map sprite and Magitek train palettes:** Advance's brighter colours (you chose the
  SNES look for the world map).
- **Title logo, fonts, status icons, credits and ending graphics:** Advance's own art; the
  title logo and fonts are ported; the ending cast names are the next item (your decision).

## 3. Not found byte for byte (1372 tables), and why

| Group | Tables | Reason |
|---|---|---|
| Sound | 1064 | Advance has its own sound engine and data |
| Text (names, dialogue, descriptions, battle text) | ~40 | re-encoded; the whole Advance script is imported |
| Graphics and palettes (maps, monsters, battle backgrounds, portraits, windows, fonts) | ~60 | GBA formats; ported where Advance changed the art (portraits, fonts, title, new monsters) |
| Ending animation sprites | ~110 | Advance's own ending layout |
| Battle animation entries and scripts | 3 | 15-byte records on Advance; compared separately (summon port, sort of 2026-12-15) |
| Map tilesets, map startup events, map title pointers | 3 | Advance's own layout; new maps and startup events are ported |
| Level-up MP | 1 | the Japanese table (ported) |
| Small tables found with shorter probes | 9 | identical (world battle rates, Bushido/Blitz levels, victory poses) or one byte in the unused 10th dance background entry (no effect) |

Checked identical on the way: chests (the old note "the chest table differs" was wrong),
shops, colosseum, battle commands, natural magic, level-up EXP and HP, metamorph, rages,
steals and drops, control, sketch, weapon animations, esper data.

## 4. Proposed next steps

1. Done 2026-12-16: no Warp in Vector, the doorway.
2. Done 2026-12-16: the four "check" items are all keep SNES (see section 1).
3. Then the ending cast names (your decision of today).
