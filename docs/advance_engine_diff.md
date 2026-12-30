# Advance's engine changes (step 5, 2026-12-16)

Behaviour Advance changed in the original game's code (battle, field, menus), as opposed
to data tables (docs/advance_data_diff.md) and new content.

Sources for the leads: the Final Fantasy Wiki's 60 FF6 bug pages (read through the wiki's
API), plus what the port found earlier while comparing captures. TCRF and StrategyWiki
could not be read (one refused, one served text addressed to AI agents).

## How Advance's code was compared

Advance's battle program is a machine translation of the SNES 65816 code into Thumb:
every SNES routine has a twin, in the same order, that keeps the emulated A/X/Y in a
struct (r6), the 65816 stack in r7, return addresses in r5, and reads RAM through literal
pools holding 0x0200xxxx (the SNES addresses unchanged). So both sides can be reduced to
the same tokens: RAM address used (A3EE5), immediate (I20), call (J).

`tools/engine_diff/` (needs the user's Advance ROM; writes nothing to the repo):

| Tool | What it does |
|---|---|
| `listing.py` | exact SNES instruction boundaries from a ca65 listing (`build/en/lst/*.lst` of the `main` branch, whose banks C1/C2 equal the original ROM) |
| `engdiff.py` | the two tokenizers (65816 bytes, Thumb translation) |
| `segdiff.py` | splits both sides at every return, aligns the pieces in order, prints the pieces that differ |
| `report.py` | drops translation noise, names the source file/label, flags spots next to `LANG_EN` |
| `twins.py` | field and world code: finds each routine's twin anywhere, prints what differs |
| `pair.py` | token diff of one SNES range against one GBA range |
| `gshow.py` | Advance code as pseudo-65816 (literals resolved) |

Battle bank C2 against GBA 0x076000-0x09A000: 410 SNES pieces, 266 identical, 57 spots
left after filtering, all read. Most are Advance's own systems (bigger item/spell lists,
new variables such as $2F36/$2E75 in the window code, the new esper attacks with fixed
damage 1/2000/9999), Japanese-vs-US differences (Advance follows the Japanese code where
the disassembly has `LANG_EN` blocks), or a `php`/`plp` translation that duplicates a few
instructions. The real changes are in the table below. Bank C1 (battle graphics) could
not be compared: Advance rewrote most of it natively (only 7 blocks of 25+ tokens match).

## Results

| # | Change in Advance | SNES behaviour | Found / tested | In the port |
|---|---|---|---|---|
| 1 | Magic damage saturates at 65,535 | the base damage wraps (Ultima, level 55, magic 255: 372/400/375) | both systems: Advance 9999 x3, port 9999 x3 | `BUGFIX_MAGIC_OVERFLOW` |
| - | Magic damage, exactly: the product keeps to 21 bits (its top byte is limited to $1F), only the sum with 4 x power is capped at 65,535 | - | GBA 0x08556A; run side by side (2026-12-29): until build 24 the port capped the product too (up to 3 % more on targets with very high Magic Defense) | `BUGFIX_MAGIC_OVERFLOW` |
| - | Physical damage: level x strength stays at 65,535 | wraps: a level 99 character with Gauntlet, a strong weapon and high Vigor, or a monster with high Battle Power, hits far too weakly | GBA 0x085770; side by side | `BUGFIX_PHYS_OVERFLOW` |
| - | A monster hit by an attack that removes it (special effect 35: X-Zone and the like) loses Reraise and can't be targeted any more | it keeps both | GBA 0x089336; side by side | `BUGFIX_BANISH` (Air Anchor uses the same SNES code and stays as it was, as in Advance) |
| - | Who drains with a weapon is not marked as attacked by the target | he is, and may counterattack for nothing | side by side: a carry that Advance's Valor check clears | `ValorEffect` ends with carry clear |
| 2 | Mantra (Chakra) when confused: **no change** | one target: divide by zero = 65,535 ("Miss" on an ally) | Advance's Mantra routine (0x8B0F4), its divide (returns $FFFF on /0, like the SNES hardware) and its confused targeting are the SNES code; same spell data | nothing to port (the wiki is wrong) |
| 3 | An attack that inflicts Imp, and does not remove status, misses an Imp-immune target (`ImmuneStatus1` bit $20 clear); also in the Vanish shortcut | Rippler swaps statuses even when it says Miss | Advance CheckHit (0x81D22, 0x81F14); port test: Rippler on an Imp-immune monster, fix off swaps Haste+Protect, fix on misses; normal monster still swaps | `BUGFIX_IMP_MISS` |
| 4 | Trance (Morph) does not end while the character is asleep, stopped or frozen (status, or still shown on screen); the counter stays 0 and the check repeats every tick | the Revert is lost: Trance lasts the whole battle | GBA: Morph + Stop, Morph clears the moment Stop ends; SNES: never clears; new native check 0x14F37C (mask $021080 on status 2/3/4 and the shown status), called from the morph counter; port test: held during Stop, ends at once after it | `BUGFIX_TRANCE_REVERT` |
| 5 | A character who dies loses Sky (Retort) | Sky set before a KO survives the revive; with the "died" bit left set, any physical attack on the field triggers it ("psycho Cyan") | Advance's "set dead flag" routine (0x8C5BC) clears $3E4C bit 0; the died bit is still kept, so Sky used after the revive still misfires, as the wiki says | `BUGFIX_SKY_KO` |
| 6 | Banon riding a chocobo on the world map shows Terra (sprite $00, palette 2) | garbage rider (guests have no riding frames) | Advance world chocobo init (0x41930): `$11FB = $11` -> 0, `$11FC` = 2; port capture: fix off garbage, fix on Terra | `BUGFIX_BANON_CHOCOBO` |
| 7 | Reflected beneficial spell: target keeps its facing | wiki: target faces the wrong way while the spell plays | **not reproduced on the SNES side**: Haste cast on a monster with Reflect bounces to Edgar; his glowing copy (drawn on BG1, sprites hidden) is the same as for a direct Haste on him: BG1 tilemap and tiles identical in video memory, screenshots match the direct glow (0.74) better than its mirror (0.53). An earlier visual reading said he turned; that was wrong. Advance (Jidoor save, bounce to Locke): no turn either | nothing to port (both behave the same in the tested scene) |
| - | Frozen: when it wears off, the pending-action flag ($3AA0.5) is cleared; fire thaws through the same path (freeze counter set to 1) | the flag stays set; fire leaves the counter running | Advance timer (0x952B6) and status code (0x8BB36); found by the comparison, not in the wiki | `BUGFIX_FROZEN` (8-bit write: Advance's 16-bit one also zeroes the next slot's Reflect counter) |
| - | Doom / instant death on an undead target protected from instant death does nothing | a character is revived at full HP, a monster killed | Advance target effect $35 (0x8977C) | `BUGFIX_UNDEAD_DOOM` |
| - | Vanish shortcut: instant death on a protected target loses Vanish and takes the normal checks (miss) | auto-hit | Advance CheckHit | `BUGFIX_VANISH_DOOM` now follows Advance's structure |
| - | Evade uses Evade for physical attacks | MBlock | Advance CheckHit (extra read of $11A2) | `BUGFIX_EVADE` (already) |
| - | Level reset glitch | - | - | Advance-only bug (US/EU): not ported |
| - | Pincer attack fix | - | - | European Advance only: not in the US ROM |

All fixes are `def_config` switches in `src/common/const.inc` (`EXTRA_ASMFLAGS="-D NAME=0"`
builds without one).

## The last six spots (read 2026-12-28)

- GBA 0x078DBE is RandMonsterAction (action_1.asm @0634): what a confused or berserk
  monster does. `$1FF9,x` is the monster id ($2001 - 8), 0x08726B86 is MonsterControl. Same code.
- init_target.asm @2752: Advance has two LoadMagicProp (8-bit id 0x084A24, 16-bit id
  0x084940); the 16-bit ids are covered by the port's own spell code.
- main_3.asm @629b: the routine has two entries (8-bit and 16-bit A). Same code.
- battle_end.asm @47ed: the listing was read with the wrong accumulator width. Same code.
- win.asm @5f07: the prize for every win against 11 formations (ex/reward_ex.asm).
- target_effect.asm @3ad1: a change. Control misses a **Frozen** monster in Advance
  ($29 -> $2B). Ported: `BUGFIX_CONTROL_FROZEN`.

## Both games' battle code on the same numbers (2026-12-29)

Reading the code had missed the four changes marked "side by side" above, so the routines were
run: the port's in `test/w65.py`, Advance's Thumb translation in the same kind of interpreter,
both on the same random battle (memory of four real battles, all battle values of characters and
monsters, the attack and the random number at random), and everything they write in $A0-$FF,
$11A0-$11B9 and $3000-$3FFF compared. The two use the same addresses there. It needs no emulator.

- **All routines**: the 316 pieces of battle code with a twin in Advance, 24 cases each. 269 do the
  same. Of the rest, the ones that read their caller's stack, the script pointers or the item
  tables were run the proper way (next lines); the others start, end or draw a battle and wait for
  the screen, or have a table's address where the tool looked for code: these 20 or so were read only.
- **Hit check, damage, damage modification, damage cap**: 200 to 300 cases each, the same.
- **Special effects of attacks**: all 88 on the target side and all 88 on the attacker side, 40
  cases each: the same, but for the two kept differences below, Valiant Knife (Advance caps a sum
  that cannot get that high) and cases a battle cannot have (Sketch on an empty place).
- **Monster scripts**: all 423, the main and the counter part, 8 random battles each: same actions,
  same variables (3,384 runs); the 14 "misc." script commands, 16 cases each: the same.
- **Items worn**: all 271, 12 cases each: same stats, attack, defense, protection and relic effects.

Kept as in the American SNES game, which has its own fixes there and Advance (following the
Japanese code) does not: an instant-death weapon does nothing on the later hits of a Jump, and
Control has its own flag for the menu ($3E4D.0).

In a real battle (Snes9x): a level 99 character with the Gauntlet, Vigor 128 and a sword of power
255 hit for about 1,550 on build 24 and hits for 9,999 on build 25.

`test/battle_rules.py` (in `make check`) holds one test for each changed rule; every one of them
fails on the original game.

## Field and world map code (read 2026-12-29)

Bank C0 (field) and bank EE (world map) against GBA 0x000200-0x060000, with
`tools/engine_diff/twins.py`: Advance keeps the same machine translation there, in another
order, so each SNES routine is matched to its twin by the RAM it uses. Drawing code
(scrolling, windows, HDMA, sprites, text) is Advance's own and is not compared.

- **Random encounters, the Veldt, chests, doors, party movement, treasure and poison rules,
  random NPC steps, collisions, party switching, new game**: same rules and tables.
  (A few object routines were rewritten in C at 0x13EF00-0x13F800; the random step, 0x13F664,
  was read there: same rule.)
- **Scene start (event command $3B)**: a change. Taking the control away from the player also
  sets the party's speed to 2 (GBA 0x006472), so a dash or the Sprint Shoes do not carry over
  into the scene. Ported in `EventCmd_3b`.
- **Poison step in a dungeon**: Advance's mosaic goes up to 4 pixels (`$11F0` = 3), the SNES up
  to 16 ($0F). Only the look; the SNES effect is kept, like the flashes. The world map is the same.
- **Menu**: locked on maps $0DE, $0DF and $1AF: already in the port.
- **World map**: Gigantuar's tile, the Leviathan ferry's bits, Banon's chocobo: already in the
  port. Buttons are remapped for the GBA. Nothing else.

Bank C3 (menus) cannot be compared this way: Advance's menus are new code (5 routines match).

## Menu rules (compared in play, 2026-12-29)

The same characters, items and relics were put into both games (Advance on the mGBA core, the
port on Snes9x) and the same menu buttons pressed.

- **Optimum**: 420 combinations (14 characters, 6 bags of weapons and armour, 5 relic pairs).
  One difference: with the Genji Glove and no second weapon, or the Gauntlet and a weapon for
  one hand, Advance equips a shield; the SNES leaves the hand empty. Ported (`EquipOptimum`).
- **Items used from the menu**: $E6-$FE on five conditions (hurt, all statuses, KO, partly
  hurt, petrified): same effect and same number left. Tent and Sleeping Bag also at a save
  point. One difference, kept as on the SNES: Advance does not let a KO'd
  character be renamed.
- **Whom the target cursor starts on**: a difference. On Advance it starts on the first member
  with an ailment that the item or spell cures (a KO'd member only for what revives), else on
  the first member; the SNES always on the first. Ported (`TargetCursorEx`), 183 cases equal.
- **Healing magic from the menu**: on oneself (90 cases) and on another member (72): same HP,
  MP and ailments.
- **Shops**: price of the first thing in every shop reached by a script, with Edgar (half price
  in his shops) and others leading: 91 cases, same. Selling tried once.
- The Coliseum's table is part of the data comparison (advance_data_diff.md).
- **Sort** (Items): a difference. Advance has its own order for all 270 items (270 words at GBA
  0x159710); the SNES groups them by icon and keeps the order inside a group. Ported
  (`SortItemsByIcon`), the same result on five bags of 14 to 250 items.
- **Optimum with the 15 new items**: 280 combinations, same gear and same bag. It showed a fault of
  the port: with the Gauntlet a new weapon was equipped as the old item with the same low number.
- **Chests**: all 286 of the original opened by script beside the SNES game: same contents and
  battles.
