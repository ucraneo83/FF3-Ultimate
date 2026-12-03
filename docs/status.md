# FF6 Advance port: status after P4 (2026-12-03)

Branch `advance` (P4 not committed yet, not pushed). `main` stays vanilla.

## Done
| Area | What works |
|---|---|
| Base | 4 MB ROM, evade and Vanish/Doom fixes (Sketch was already fixed in v1.1), debug build and test harness |
| Movies | PSX opening and ending through MSU-1 (the opera clip is a trailer, left out on purpose) |
| GBA data tweaks | Advance's changes to items, magic, characters and monsters |
| Items | 16-bit item ids; the 15 new items work in menus, shops, battle and events |
| Monsters | 39 new monsters with stats, AI and graphics (4 new sprites, 35 recoloured SNES ones) |
| Espers | 4 new espers: data, menus, learning, summons |
| Spells | Flood, Gravija, Valor |
| Dragons' Den (P0-P3) | 16 maps, events, dialogue, 69 formations, random battles, 26 chests |
| Original maps (P4) | Den entrance, Leviathan and Gilgamesh scenes, esper rumors, Excalipoor auction |

## Missing
| Area | What is left |
|---|---|
| P5: Soul Shrine | The area and the "cleared game" save |
| P6: regression | Check that the original game is unchanged; compare against the GBA |
| Bestiary and music player | Not started, and not yet in a phase |
| Advance's 177 rewritten original events | Not ported (your choice: new content only) |
| Retranslation | By your rule, SNES text stays; GBA text only for new content |

## Known gaps in finished work
- New items: cannot be thrown, no Jump animation, refused by the colosseum; new weapons reuse SNES animations.
- To check: whether Advance gives new items through monster drops, steals or the colosseum.
- New espers reuse SNES summon animations.
- New monsters: special attack names are placeholders; their battle dialogue is missing.
- One den dialogue line (3251) is a placeholder.

## Not tested
- A real play-through: the den (puzzle order, after battles) and the P4 scenes in the right story state.
- The ending movie reached from a live game.
- Real hardware (FXPak).

Suggested for P5: Opus, high.
