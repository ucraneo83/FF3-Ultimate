# Menu font and design port: audit (2026-12-04)

Goal (user): give the SNES field menus the GBA's font and menu design.
Compared screen by screen: GBA ROM with a cleared save (Falcon deck) against the
SNES debug ROM (main menu, Items, Magic, Equip, Status, Config).

## What can and can't be taken from the GBA
- **Data, yes:** the menu font (glyphs and widths), window border tiles, the
  window gradient colours, the cursor, and the screen layouts (measured here,
  or read from the GBA code where needed). All of it is extracted from the
  user's ROM at build time and never committed.
- **Code, no:** the GBA menus are compiled ARM/Thumb code. It is a reference
  for behaviour and coordinates only. The SNES side has to be written in 65816.
- **Screen size:** GBA 240x160 (30x20 tiles), SNES 256x224 (32x28 tiles). The
  GBA screens can't be copied 1:1. They have to be re-laid out for 8 more
  tile rows, keeping the GBA's arrangement and look.

## Differences found
| Element | GBA | SNES now |
|---|---|---|
| Font | Proportional, 8 px tall, most letters 4-5 px wide (128 glyphs: 47 are 5 px, 14 are 4 px) | Fixed 8x8 cell per letter |
| Effect of the font | Full words fit: "Magic Defense", "Phoenix Down", "Command Settings" | Abbreviations: "Mag.Def", "Cmd.Set" |
| Window fill | Dark navy, one gradient over the whole screen (top 8,27,65 → bottom 0,4,11) | Light blue gradient per window, user colour from Config |
| Window border | Thin: 3 px (light gray, dark gray, black) | 3D bevel, 4 px, white highlight |
| Cursor | GBA hand (similar shape) | SNES hand |
| Button prompts | L/R icons for character switching, A Confirm / B Back, "A Next" | None |
| Main menu | One window per area: commands (adds Formation, QuickSave), location name window, Time/Steps/Gil | Four portraits, commands, Time, Steps/Gp |
| Items | Use / Sort / Rare bar, title box, 2 columns with ":", description at bottom | Same idea, different spacing |
| Magic | Category window (Espers/Magic, then Bushido, Blitz, Lore, Rage, Dance), round spell icons, description + MP Cost at the bottom | Icon + name, description and MP at the top |
| Equip | Equip / Optimize / Remove / Remove All, full stat names, description at bottom | Abbreviated stats, arrows |
| Status | Current EXP / For next level, Commands box, A Next | Your Exp / For level up |
| Config | Full option names, help text for every option, A/B prompt box | Abbreviated, no help text |

## How the font could be done
1. **GBA glyphs in the fixed 8x8 cell.** Cheap and safe (only the font
   graphics change), but it doesn't give the GBA look: letters stay 8 px
   apart, so the long GBA words still don't fit.
2. **Proportional text (VWF), recommended.** Each piece of menu text is drawn
   into its own tiles at 4-5 px per letter, as the GBA does. This is what makes
   the GBA layouts possible. Cost: a shared text renderer in the menu code,
   VRAM for unique text tiles (e.g. a 20-name item list ≈ 240 tiles ≈ 7.5 KB),
   and redrawing rows when lists scroll (the paused item-list trial,
   `src/ex/vwf_menu.asm`, already does this for one list). The NMI transfer
   budget (~5-6 KB per frame) means long redraws spread over a few frames.

## Proposed phases (if the questions below are answered)
| Phase | Work | Rough time |
|---|---|---|
| M1 | Window style: GBA navy gradient, GBA border tiles, GBA cursor, on every field menu | ~1 h |
| M2 | Shared VWF text renderer for field menus (strings, numbers, gray/teal colours, scrolling lists) | ~3-4 h, the risky part |
| M3 | Screens one by one, in GBA layout: main, Items, Skills (Espers, Magic, Bushido, Blitz, Lore, Rage, Dance), Equip, Relic, Status, Config, Save/Load, Shop, party select | ~30-45 min each, ~6 h |
| M4 | Regression: every screen against the GBA capture, plus the existing menu regression | ~1 h |

Not included: battle menus (own code and font; separate audit if wanted),
QuickSave (a suspend-save feature, not a menu change), the dialogue font.

## Questions for the user
1. **Wording.** The GBA menus use the GBA translation ("Abilities",
   "Strength", "Attack", "Magic Defense", "Relics", "Sort"). The text rule so
   far is SNES text for SNES content. Should the menus switch to the GBA
   wording, or keep SNES words in the new font and layout?
2. **Font method.** Proportional (recommended, needed for the GBA layouts) or
   GBA glyphs in fixed cells?
3. **Window colour.** GBA navy everywhere, or keep the SNES Config window
   colour option (the GBA has none)?
4. **Extras.** Port the GBA additions too: Config help texts, A/B/L/R prompts,
   the location name window, Formation in the main menu?
5. **Battle menus.** In scope now, or later?
