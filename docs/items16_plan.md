# Plan: extended item ids (SNES 256 → 271 items)

Decision (user, 2026-12-01): keep every SNES item and add the 15 GBA items
($100-$10E) by extending item ids past 8 bits.

## Scope (survey: build/survey_items.py)

Direct code references: inventory ids $1869 (58) and quantities $1969 (40),
ItemProp (108), ItemName/ItemDesc (23), character equipment slots (17).
About 250 sites, plus ids passed in registers, the battle inventory, menus,
event commands and these data tables with 1-byte item ids:
shops (8 per shop), treasure chests, monster steal/drop (4 per monster),
colosseum (wager + prize), Metamorph sets, character starting equipment,
event give/take item commands, item → attack links.

## Design: 9-bit ids, high bits stored separately

271 items need 9 bits (up to 512). Instead of doubling every id byte:

- **Ids in registers become 16-bit** wherever an item id is handled.
- **Saved data (SRAM)**: keep the 1-byte ids and add high-bit arrays:
  inventory 256 slots → 32 bytes; equipment 16 chars x 6 slots → 16 bytes.
  Needs ~48 free bytes in the saved RAM area. Old saves stay mostly readable
  (all high bits 0 = SNES items), so this breaks less than full 16-bit ids.
- **Item "empty" stays $FF** (low byte $FF with high bit 0), so the 15 new items
  use $100-$10E and never collide with it.
- **Data tables**: shops, chests, steals/drops, colosseum, Metamorph get a
  high-bit companion table or a widened format, whichever is less code.
- **Item tables** (ItemProp 30 bytes x 271, names, descriptions) move to the
  expansion bank $F0 and are indexed by the 16-bit id.

## Phases (each builds and is tested before the next)

1. Find ~48 free bytes of saved RAM; move the item tables to bank $F0 and add
   the 15 GBA entries (stats from GBA item_prop, names re-encoded). No behavior
   change yet; the ROM must still play normally.
2. Inventory + menus (Items, Equip, Relic, shops, sorting): 16-bit ids.
3. Battle (Item, Throw, equipment effects, steal/drop, Metamorph).
4. Field/events (give/take item, chests, colosseum).
5. Put the new items where Advance has them (Dragons' Den, Soul Shrine, etc.).

Test at each phase with the harness: menus via input scripts, battle via
battle_test.lua, plus a regression check that existing items still work.
