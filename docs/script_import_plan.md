# FF6 Advance: GBA script import plan

Goal (user, 2026-12-04): replace the SNES text with the whole GBA script:
dialogue, battle text and descriptions. Names, menus and locations already use
the GBA text. As before, the text is extracted from the user's GBA ROM at build
time (`tools/gba_text_import.py`) and never committed.

## Survey (2026-12-05)

Measured on branch `advance` at `ce87ca5`. The import was run with `--all`, a
build was attempted, and then everything was put back. The rebuilt ROMs match
`release/` exactly (CB70C0AC / 07E48E46).

| Text | SNES size | GBA size | Fits now? |
|---|---|---|---|
| Field dialogue (3262 entries) | 124,343 B | 144,094 B (+16%) | No: the 2-bank block (CD/CE, $1F100) is 16,862 B short |
| Battle event text (`battle_dlg`) | | 12,462 B | No: bank D0 is 686 B short |
| Attack / battle messages (`attack_msg`) | | 1,691 B | Yes |
| Monster AI dialogue (`monster_dlg`) | | 6,875 B | Yes |
| Descriptions (433 entries, 8 lists) | | | See below |

- **Free ROM:** banks F5-FF are empty, about 700 KB.
- **Id alignment checked:** GBA dialogue ids 0-3083 are the SNES ids. Of the
  689 entries with a speaker in both versions, the 61 that differ are GBA
  renames (Vicks→Biggs, Madonna→Madeline, Impresario→Conductor, Ziegfried→
  Siegfried), not shifts.
- **Dialogue the converter cannot do alone:** 27 entries.
  - 14 explain GBA controls (55, 607, 610-613, 616, 628, 878, 934, 1315, 1318,
    2615, 2963): the tutorials, the 3-party battles, the chocobo and the
    airship. They need SNES wording, like 3129 already has
    (`DLG_SNES_CONTROLS`).
  - 12 are too wide or too long for the SNES window: the intro narration 6-8
    (centred pages), the choices 362/363 (three-way), 1319, 1519, 1756, 1784,
    1790, 1793 and 1829. They need hand reflow or shorter choices. 3251 is the
    icon table and is not shown.
- **Descriptions:** line counts at full window width (223 px):

  | Font | 1 line | 2 lines | 3 lines | 4 lines |
  |---|---|---|---|---|
  | SNES big font | 93 | 235 | 88 | 17 |
  | GBA small menu font | 312 | 120 | 1 | |

  The GBA draws descriptions in its small menu font, both in the bottom window
  and in the narrow target column. That font is already in the ROM (VWF,
  `menu_font.bin`).

## Engine changes

1. **Dialogue in 3 banks.**
   - Move segment `dialogue` to F5-F7 with a fixed block of about $23400.
   - The reader already carries the bank byte across bank boundaries (`inc $cb`
     in `src/field/text.asm`).
   - Only `GetDlgPtr` has one bank switch (`DlgBankInc`). It gets a second
     threshold: `DlgBankInc` becomes 2 words, generated in
     `src/text/dlg.asm`. That is about 12 bytes in C0, which has about 2 KB
     free.
2. **Re-optimised DTE table.** The 128 two-letter codes would be chosen for the
   GBA text instead of the SNES text. It saves space only: no runtime change.
3. **Battle event text.** Move `battle_dlg_ptrs` and `battle_dlg` to a free
   bank. This is a config change only: the reader uses `f:BattleDlgPtrs` and
   `#^BattleDlg`. Bank C1 (full) is not touched.
4. **Descriptions in the GBA font.**
   - The description renderer (big font into BG3 tiles $6800-$6B7F) switches
     to the GBA menu font glyphs and widths, with 8-pixel lines like the GBA.
   - The build-time wrap targets the full-width window: 2 lines, and the one
     3-line text gets a third line.
   - The narrow target column re-wraps at run time (`ItemTargetRenderDesc`)
     using the small widths.
   - Screens: Items, item/magic target, Skills (magic, espers, lores,
     bushido, blitz), Equip/Relic, Shop, esper bonus.
   - As built (S4): the importer keeps the GBA line breaks when each line
     fits 224 px and re-wraps otherwise. The target column is 9 columns of
     10 tiles with 12-px lines (at most 6). The description text buffer
     moved to `DESC_TEXT` ($7EA9A0, 192 bytes): the old 80-byte buffer at
     $7E9EC9 overflowed into the window tile table. The magic, lore, esper
     and bushido/blitz description segments moved to bank F0 (EN) because the
     longer text overflowed their fixed blocks. Equip/Relic draws 2 lines
     (BG1 B rows 14-15; the BG1 copy now covers row 15). The MP Cost label on
     Skills moved to column 23 so it clears line 2.

## Phases

Status (2026-12-05): all phases done. S1 b3c63ec, S2 a636da7, S3 fd3fabb,
S4 b505536, S5 docs and release.

| Phase | Work | Check |
|---|---|---|
| S1 | Dialogue engine: 3 banks plus the new DTE table, still with the SNES text | Builds; the regression set passes; spot-check dialogue (intro, a shop, the opera) |
| S2 | GBA dialogue: `dlg` whole in the default import; the 14 control lines reworded for the SNES pad (draft for the user's OK); the 12 long entries reflowed by hand | Dialogue sheets (`dlg_show.sh`) for samples: narration, choices, name variables, timed lines, the opera, the 3-party scenes |
| S3 | Battle text: `battle_dlg` moved; `attack_msg`, `monster_dlg` and `battle_dlg` whole | Battle captures of top-window and bottom-window messages; line widths |
| S4 | Descriptions in the GBA font; all 8 description lists whole (esper attacks keep the "Name:" prefix, as the GBA does) | Menu captures against the GBA pairs (`m4pairs.py`), then the full regression |
| S5 | Docs, release, memory | `fin2.sh`, release build |

Rough effort: S1 about 1 h, S2 2-3 h, S3 about 1 h, S4 3-4 h, S5 under 1 h.

## Decisions for the user

1. **Descriptions in the GBA small font** (recommended: it is how the GBA draws
   them, and it fits 2 lines) or the SNES big font with up to 4 lines (needs
   taller windows).
2. **Control tutorials:** reword the 14 GBA-control lines for the SNES pad (my
   draft, your OK), as done for 3129.
3. **Battle text and timing:** cutscene dialogue timers convert by the
   measured factors (wait ×0.75, timed key ×2). Battle regression captures
   will differ from vanilla wherever message length changes, so the
   "identical to vanilla" battle comparison stops applying to text.
4. **Out of scope unless you want it:** the ending's staff roll and cast text,
   which are drawn by the ending code, not the script.

## Risks

- Scenes timed to text (the opera, the intro narration) can drift with GBA
  line lengths. They need checking in captures.
- The DTE change touches every dialogue string, so S1 is checked with the SNES
  text first.
- Dialogue that mentions GBA-only controls in entries not caught by the
  pattern. The importer reports any new hits.
