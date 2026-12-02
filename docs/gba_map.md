# FF6 Advance (GBA, USA, BZ6E) data map

ROM: `Final Fantasy VI Advance (USA).gba`, 8 MB, CRC32 D708F5AB.
Found by searching for the SNES tables' bytes (tools: build/gba_find_tables.py,
build/gba_diff_tables.py). Offsets are file offsets (GBA address = 0x08000000 + offset).

## Tables in SNES format

| Table | GBA offset | Entry | SNES entries | Notes |
|---|---|---|---|---|
| item_prop | 0x62CC64 | 30 | 256 | 4 entries changed; more entries follow |
| magic_prop | 0x62BC34 | 14 | 256 | 7 changed (incl. slots $36-$38 redefined); more follow |
| genju_prop (esper spells) | 0x62A480 | 11 | 27 | unchanged; more follow (new espers) |
| char_prop | 0x62ACAC | 22 | 64 | 1 byte changed (char 9, byte 17) |
| monster_prop | 0x73798A | 32 | 384 | 53 changed; more entries follow |
| monster_items | 0x71BB9C | 4 | 384 | unchanged |
| shop_prop | 0x62A000 | 9 | 128 | unchanged |
| treasure_prop | ~0x62B2BC | | | |
| battle_prop | ~0x61BA3C | | | start differs |
| ai_script | ~0x728000 | | | differs |
| monster_rage / sketch / control | 0x5FCE18 / 0x5F78EE / 0x726B86 | | | |
| map_prop | ~0x6E1880 | | | |
| battle_cmd_prop | 0x62A5D8 | | | |
| level_up_exp | 0x62ABC8 | | | |

Not found (re-encoded on GBA): all text (names, descriptions, dialogue,
battle messages), monster/map/portrait/font graphics, event script, sound.

## Changes to existing SNES data

- Monster byte 20 (status immunity 1) gains $10 = **Vanish immunity** on 49
  bosses (Atma Weapon, Doom Gaze, the 8 dragons, Ultros, Phunbaba, Atma...).
- Monster byte 31 (special attack) gains $80 on Ninja, Doom Dragon, Covert, Junk.
- Monster $FB (Veteran) byte 18: $10 -> $00.
- Magic: Raise/Arise byte 13 lose $20; Dezone/Imp byte 3 lose $08;
  slots $36-$38 completely redefined.
- Items: Atma Weapon byte 2 +$80; Heal Rod byte 14 $01->$41;
  Merit Award byte 2 $3F->$07; Echo Screen byte 0 $66->$26.
- char_prop char 9 byte 17: $6E -> $FF.

## Text

Name text encoding: A-Z = $20-$39, a-z = $3A-$53, 0-9 = $54-$5D, space = $FF,
item icons $E3-$F4. (Dialogue may use a different, compressed encoding: TODO.)
Tool: build/gba_names.py.

| List | GBA offset | Entry | Count |
|---|---|---|---|
| Esper names | 0x79C570 | 8 | 31 (27 SNES + 4 new) |
| Item names | 0x79A00E (item 0 "Dagger") | 1 icon + 8 | 271 (256 + 15 new) |
| Monster names | 0x722C94 | 8 | 423 (384 + 39 new) |

## New content (by index)

- **Espers $1B-$1E:** Leviathan, Cactuar, Diabolos, Gilgamesh. The code takes a
  separate path for esper ids > 26. Esper records combine genju_prop (11 bytes)
  and 14-byte spell-format entries at 0x62CA34 (= magic_prop entry 256+).
- **Items $100-$10E (15):** Apocalypse, Zwill Crossblade, Zanmato, Oborozuki,
  Longinus, Godhand, Save the Queen, Stardust Rod, Angel Brush, Final Trump,
  Gungnir, Dueling Mask, Scorpion Tail, Bone Wrist, Excalipoor.
  item_prop holds 271 entries (0x62CC64-0x62EC26; level_up_hp follows at 0x62EC28).
- **Monsters $180-$1A6 (39):** Armodullahan, Abaddon, Plague, Zurvan, Crystal Dragon,
  Shield Dragon, Hexadragon, Dinozombie, Dragon Aevis, Great Dragon, Magic Dragon,
  Death Rider, Vilia, Flan Princess, Gargantua, Malboro Menace, Dark Behemoth,
  Abyss Worm, Maximera, Earth Eater, Neslug x2, Omega Weapon, Red/Blue/Gold/Skull/
  Storm/Earth/Holy/Ice Dragon, Kaiser Dragon, Gilgamesh, Gigantuar, Leviathan,
  Guttrunghast x4.

## SNES limits to solve

- Items: SNES item ids are 1 byte and all 256 are used (255 items + Empty).
- Monsters: 384 on SNES; 423 needed.
- Espers: 27 on SNES; 31 needed (the esper ownership bits are 4 bytes = 32, so they fit).

## Battle animation data

- ItemJumpThrowAnim (SNES $D10040, 257 bytes, index = item + 1) is at GBA
  0x629CAA, unchanged, followed by 15 bytes for items $100-$10E:
  `32 21 43 21 65 01 43 54 01 81 65 00 0D 00 32`
  (Apocalypse ... Excalipoor). Not used yet (bank $C1 is nearly full).
- WeaponAnimProp (128 x 8 bytes) is unchanged in the GBA (0x0BF830) and not
  extended; the SNES build maps new weapons to existing entries
  (src/ex/items_btl.asm NewWeaponAnimItem). Advance's own mapping for new
  weapons is not found yet (its battle code is recompiled 65816; the table
  is read at 0x080D3C2C).

## Applying Advance's changes to existing data

`tools/gba_patches.py make` diffs the SNES and GBA copies of ItemProp,
MagicProp, CharProp and MonsterProp (the 384 original monsters) into
`assets/gba_patches.txt` (80 byte patches); the Makefile applies them after
linking (`apply`, which checks the old byte). Everything else compared
(Genju, battle commands, colosseum, natural magic, level-up exp, shops,
monster items/control/sketch/rage) is identical. The only changed AI script
is Kefka at the esper gate (edited in src/battle/ai_script.asm).

Not covered yet: the chest table differs a lot but my offset for it in the
GBA ROM is unverified (0x62B2BC); battle formations and event scripts were
not compared; spells $36-$38 were redefined by Advance but have no names yet.

## Code references

Thumb accessor functions with literal-pool pointers to these tables are at
~0xF5200-0xF5640 (e.g. item table referenced as 0x0862CC40 at 0xF53AC/0xF5420).
Their bounds checks give the table sizes (next step: disassemble).

## Monster graphics (FF6 Advance USA)

| What | GBA offset | Format |
|---|---|---|
| Header | 0x6E7000 | u16 entry count (459), u16 palette offset from 0x6E7004 |
| Graphics entries | 0x6E7004 | 6 bytes: u16 gfx offset/16 from 0x58FF64; u16 palette field (bit 0 = 16x16 stencil, bit 1 = 8 colours, bits 4-15 = palette byte offset); u16 stencil offset from 0x6EAA90 |
| Tiles | 0x58FF64 | 4bpp linear, only the tiles the stencil marks, row by row (same order as SNES) |
| Stencils | 0x6EAA90 | small: 8 bytes as SNES; large: 16 little-endian halfwords (bit 15 = leftmost), i.e. SNES bytes swapped |
| Palettes | 0x6E7004 + header offset | BGR555, brightened per channel vs SNES (colour 1 forced to black) |

Entries 0-383 = SNES monsters, 384-415 = espers/special (same as SNES),
416-419 = exact duplicates of entries 420-423 (Gilgamesh/Gigantuar/Leviathan/
Glutturn_1's own gfx+stencil, byte for byte), 420+ = new monsters ($180 + k ->
entry 420 + k). No separate "new esper icon" art exists: when the esper system
is built, the Advance esper name list (GBA 0x79c570, 8 bytes/entry, 31 entries:
Ramuh..Phoenix = ids 0-26 matching SNES's 27, then 27=Leviathan, 28=Cactuar,
29=Diabolos, 30=Gilgamesh) should just reuse monster entries 420/421/422/423 as
those 4 new espers' icons (same convention as IFRIT_BOSS/ESPER already does for
the original 27: a monster-sized sprite entry, not a separate smaller icon).
Identity of which new monster matches which new esper name is not yet confirmed
(Cactuar/Diabolos don't obviously match Gigantuar/Glutturn thematically; needs
the real esper-id -> gfx-index link, not found yet, before wiring this up).
372 of 384 SNES sprites are byte-identical after format conversion.

The SNES build (tools/gba_monster_gfx.py -> src/gfx/monster_gfx_advance.inc):
35 new monsters reuse an SNES sprite with a new palette; Kaiser Dragon,
Gilgamesh, Gigantuar and Leviathan get new sprites in segment monster_gfx_ex
(bank F1, ids $7000+ = 32-byte tile index, see AddMonsterGfxOffset_ext).
31 palettes (brightening reversed with the inverse of the measured curve),
1 small and 5 large stencils are appended to the SNES tables. Big monsters
need a formation with vram map 6 (one 16x16 slot).
