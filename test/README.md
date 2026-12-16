# Test harness

Headless tests run with the Mesen2 harness (`mesenh <home> <rom> <script.lua> [timeout]`).
Settings are passed as environment variables; output goes to `$BOOT_OUT`.

## Builds

    make ROM_VERSION=1                 # build/en/rom/ff6-en.sfc
    make ROM_VERSION=1 DEBUG=1         # build/en/rom/ff6-en-debug.sfc (no intro, test party)
    make ROM_VERSION=1 DEBUG=1 EXTRA_ASMFLAGS="-D BUGFIX_EVADE=0"   # toggle a fix

Objects rebuild automatically when the flags change.

## make check (scripted checks with PASS/FAIL)

`make check` builds both ROMs and runs every check of `test/checks.txt` with
`test/check.lua` (`tools/run_checks.py`, 3 at a time with `-j 3`, about 20 minutes).
Each check boots a ROM, presses buttons, pokes RAM or starts a battle, and at chosen
frames hashes the emulated video memory (VRAM, palettes, sprites) and compares it with
`test/check_golden.txt`; it also fails if the CPU leaves ROM (a crash) or the run stops
early. Current checks: the debug field, the nine main menu screens, a dialogue with a
portrait, a battle won, the five summons (Ramuh and the four Advance espers), Flood,
Gravija, Valor, the new items in the inventory.

- After an intended change of how something looks: `python3 -I tools/run_checks.py
  --shots NAME` writes screenshots to `build/check/NAME/`; look at them, then
  `--bless NAME` records the new hashes.
- Each run uses its own copy of the ROM, so the harness's save RAM file
  (`HOME/Saves/chk_NAME.srm`) starts empty and is deleted afterwards.
- The harness must support `MESENH_RAM=zeros` (RAM cleared at power-on; Mesen's default
  is random RAM, which makes runs differ). Screen hashes are taken from video memory,
  not the frame buffer: the harness can read the frame buffer mid-frame.
- A deliberate break (32 bytes of the window graphics inverted) fails menu_main,
  battle_win and summon_leviathan, as it should.

## probe.lua (debug ROM)

General-purpose driver: button presses, RAM pokes, a battle start, dumps,
screenshots and an execution trace, all from environment variables. Output
goes to `probe_log.txt` (and `ring_log.txt`, `p_NNNNN.png`).

| Variable | Meaning |
|---|---|
| SEQ | `frame:button,...` presses (held 4 frames) |
| POKE / SPOKE | `frame:addr=val,...` one-time writes to work RAM / save RAM (hex) |
| HOLD | `f0-f1:addr=val,...` work RAM written every frame in that range, e.g. `321B=1` keeps slot 1's ATB gauge empty so slot 0 acts first |
| PRGPOKE | `addr=val,...` ROM writes at frame 200 (e.g. `1FB400=0A`: formation 0 gives 10 AP) |
| BATTLE | `frame:group` starts that battle group (hex) |
| WDUMP / SDUMP | `addr:len,...` work / save RAM dumped every DSTEP frames from DUMP0, and at END |
| TRACE | `name=hex,...` logs A/X/Y/P at those addresses (first 200 hits) |
| RING | `f0-f1`: records executed addresses; on the first jump outside ROM writes the last 400 to `ring_log.txt` (finds crashes) |
| SHOT0 / SHOT1 / STEP / END | screenshots, last frame |

The FF6 Advance spells (2026-12-02) were tested with it. Give Terra the spells
with `SPOKE=250:2010=FF,250:2011=FF,250:2012=FF` (SPELL_EX_LEARN, character 0).
In battle group 0 Terra's list reads Cure / Fire, -, Flood Gravija, -, Valor (the
master list is compacted in groups of 3, as in the original), so Flood is 3
downs and Valor 5 downs + right. Results: Flood 388 damage / 60 MP, Gravija
10000 -> 1250 HP / 70 MP, Valor x3 on the next Fight (335 -> 1005), Ramuh
(same id $36) still 25 MP and Ramuh's animation, AP learning shows
"TERRA learned Flood".

## boot_test.lua

Runs 4200 frames, saves screenshots at frames 900/2400/4200, and checks that the
expansion banks ($F00000-$FFFFFF) are mapped. Use the normal ROM.

## battle_test.lua (debug ROM)

Waits for the debug map, writes the battle group to $11E0 and sets $56 to start a
battle, then logs every CheckHit result (hit/miss per target, physical/magic).

| Variable | Meaning |
|---|---|
| BATTLE | battle group (hex) |
| BG | battle background (hex) |
| FRAMES | frames to run |
| SHOT_EVERY | screenshot interval (0 = none) |
| TEST | `none`, `evade` (party Evade max, MBlock 0) or `vanish` (attacks become instant-death magic on vanished targets; targets 0-1 are protected) |
| HIT_ENTRY / HIT_RTS | CheckHit entry / rts addresses (hex). Take them from build/en/lst/battle.lst when the code moves. |

Results on 2026-12-01 (group 0, the wolf):

| Test | Fix off | Fix on |
|---|---|---|
| evade (physical vs max Evade) | 14 hit / 0 miss | 0 hit / 12 miss |
| vanish (protected targets) | 3 hit / 0 miss | 0 hit / 7 miss |
| vanish (unprotected targets) | 7 hit | 8 hit |
