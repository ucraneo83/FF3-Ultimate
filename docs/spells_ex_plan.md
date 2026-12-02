# FF6 Advance spells: Flood, Gravija, Valor

The GBA adds three spells, taught by its new espers. It puts them at magic
ids $36-$38 and moves the esper attacks (Ramuh.. ) to 256+. The SNES has no
free attack id, so here they **share ids $36-$38 with the Ramuh, Ifrit and
Shiva summon attacks**, told apart by the battle command: SUMMON means the
esper, MAGIC / X-MAGIC means the new spell. Monsters never cast them (checked:
no GBA AI script of the 39 new monsters uses $36-$38; monster casts of
$36-$50 go through SUMMON).

| id | name | taught by | GBA data (magic 54-56) |
|---|---|---|---|
| $36 | Flood (black) | Leviathan x2 | all enemies, water, power 100, 60 MP, no reflect, no dodge |
| $37 | Gravija (black) | Diabolos x3 | all enemies, HP fraction 14/16, stamina defends, runic, 70 MP |
| $38 | Valor (effect) | Gilgamesh x5 | one ally / party, 20 MP, special effect $5B |

Valor (from the GBA code, which is recompiled 65816): target effect $5B sets
a per-combatant flag; in CalcMaxDmg (physical attacks not blocked by golem /
interceptor), after the zombie check, the attacker's flag is read and cleared,
and if it was set and damage < 9999, damage *= 3. The flag is cleared at
battle start and when the combatant dies (with Retort).

## Storage: extended save block (SAVE_EX)

No 36 free bytes are left in the $1600-$1fff save area, so SRAM grows from
8 KB to 16 KB (header $03 -> $04). The second SRAM page ($31:6000-$7fff) holds
a 1 KB live block at $31:6000 and one copy per save slot at $31:6000 + slot *
$400 (slots 1-3). New game clears the live block; loading copies slot ->
live (clears it if the slot has no "SX" marker: old saves); saving copies
live -> slot. Spell learn % (same format as $1a6e: 0-100, $ff = learned) for
12 characters x 3 spells lives in the live block. Future GBA content
(bestiary, new chests, ...) can use the rest.

## Phases

1. SAVE_EX block and hooks (new game / load / save). Test: save, reset,
   load; old save loads with a clean block.
2. Data: spell names (assets/text_ex/magic_name, 57 entries), descriptions,
   SpellExProp (3 x 14 bytes), genju_prop teaches $36-$38, special effect
   VALOR ($5B), learn % accessors (ext routines).
3. Field menus: Skills > Magic list of 57, MP and description of the new
   spells, esper page learn %, learning by AP after battle (+ message).
4. Battle: master spell list 54 -> 57 (+24 lores), wSpellList 79 -> 82 per
   character, spell order tables, MP / targeting / props / name / borrowed
   animation for MAGIC + $36-$38, GetMPCost uses entry 0 for SUMMON.
5. Valor: battle flag array, target effect, CalcMaxDmg x3, clears.
