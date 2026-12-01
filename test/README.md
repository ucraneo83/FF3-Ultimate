# Test harness

Headless tests run with the Mesen2 harness (`mesenh <home> <rom> <script.lua> [timeout]`).
Settings are passed as environment variables; output goes to `$BOOT_OUT`.

## Builds

    make ROM_VERSION=1                 # build/en/rom/ff6-en.sfc
    make ROM_VERSION=1 DEBUG=1         # build/en/rom/ff6-en-debug.sfc (no intro, test party)
    make ROM_VERSION=1 DEBUG=1 EXTRA_ASMFLAGS="-D BUGFIX_EVADE=0"   # toggle a fix

Objects rebuild automatically when the flags change.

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
