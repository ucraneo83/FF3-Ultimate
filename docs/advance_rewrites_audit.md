# Audit: Advance's rewritten original events

Date: 2026-12-03. Read-only: nothing was ported or changed in the game.

## What was compared

Advance has 205 extension-table entries on SNES maps (`< $19F`). 28 of them
belong to new content and are ported. The other 177 are Advance's rewrites
of vanilla events.

How the GBA uses the entries (checked in its tables):
- **Triggers** sit on the same tile as a vanilla trigger and win over it.
  The GBA's copy of the vanilla trigger table is unchanged.
- **NPCs** are added after the map's own NPCs. The vanilla NPC stays. The
  GBA's copy of the vanilla NPC table is unchanged on all SNES maps (switch,
  position and graphics bytes).
- **Startup entries** run after the map's own startup event. Most only give
  NPCs new events with `$7A` (obj_event). Those NPCs then run Advance's
  rewritten copy of their vanilla event.

Each entry and each `$7A` reassignment was paired with its vanilla event (on
the same tile or NPC, or the closest vanilla event when Advance moved a scene
to a new spot). Both were printed with the same emitter and diffed.

There were 302 units in total. 88 belong to ported new content, which leaves
214.
- **Tool:** `build/p7/audit_v2.py`.
- **Output:** `build/p7/out3/`: one diff per unit, `audit.json` and
  `classes.json`. It is GBA-derived; never commit it.

## Answers

### 1. Does future GBA content depend on the rewrites? No.
- **Switch overlap:** the new content tests 78 switches. That covers the new
  maps, the ported entries and the events they assign. The only switches it
  shares with the rewrites are `$1A0`–`$1A3`. Those are `set_case` scratch
  results (party-member checks), which the new content computes itself.
- **No xbits:** no unported rewrite uses `$E5`/`$E6`.
- **No new dialogue:** no unported rewrite shows dialogue ≥ 3084.
- **Unknown op `$68`:** it appears only in the Celes rewrite.
- **Unread switches:** switches set only by the rewrites (`$050E`, `$050F`,
  `$01C1`) are not read by the new content or by any NPC table.

### 2. Censorship: only the Celes scene.
- **Where:** map `$053`, triggers (35,14) and (35,15). Advance also copies
  them to map `$052`; vanilla has them only on `$053`.
- **What Advance removes:** the guard's wind-up poses, sfx 51 and the `HIT`
  pose (the punch). Celes still ends up knocked down.
- **Related change:** when Celes's chains are removed, Advance also drops
  Locke's three-step fiddling animation and sfx 199. That is not censorship.
- **Status:** not ported, so the SNES version (with the punch) stays.

**No dialogue is removed anywhere.** Every dialogue difference is a line
moved a little earlier or later, or a window-position flag.

## Changes by kind (214 units)

A unit can count in more than one of the first five rows.

| Units with | Count | What |
|---|---|---|
| Sound changes | 68 | Inns no longer wait for the lullaby to end (+ sfx 44); music fades; ambient SPC commands |
| Switch changes | 22 | The logic tweaks below; the rest are the same switch moved |
| Pose changes | 17 | The Celes scene; poses added or dropped elsewhere (Duncan's house, raft, Esper caves, airship) |
| Dialogue changes | 17 | Only moved lines and window position |
| Party changes | 4 | `update_party` moved (airship, free inn) |
| Only polish | 69 | Camera pans, fade speed 8→15, collision on/off (`pass_off`), positions off by a tile |
| Identical or timing only | 12 | |
| Added startups/NPCs | 39 | NPC event reassignments (to the rewritten copies) and a few switch clears |

### Logic tweaks (none needed by new content)
- **`$0127` guard (6 scenes):** Arvis's house, the cave where Locke and Celes
  meet the wall monster, the Lete River raft, the Nikeah ferry, an inn, and
  the opera Ultros scene. A branch now also requires switch `$0127` = 0.
  **In practice this changes nothing:**
  - **Never set:** no event script in either version sets `$0127`. The
    vanilla code never touches its byte (`$1EA4` bit 7), so it is always 0.
    Vanilla only tests it (Warp works only while it is 0; some party scenes
    take their normal path while it is 0). It looks like a leftover
    development flag.
  - **Same branches:** Advance turns vanilla's "if all of A, B, C, jump to T"
    into "if any is false, go on as before; else if `$0127` = 0, jump to T".
    While `$0127` is 0 that is the same branch. This was checked byte by byte
    in two of the scenes (Arvis's house, the inn).
  - **Not checked:** whether Advance's native (ARM) code ever sets it.
- **Banquet / "begin again" (`$0FA`, `$0FB`):** sets `$050E`/`$050F`
  instead of `$0514`/`$0515`.
- **Floating Continent escape and the Gestahl scene (`$189`, `$18A`):** no
  longer clear `$0654` (a World of Ruin side-quest NPC flag).
- **Daryl's tomb (`$12B`, `$12D`):** one check removed, and four flag clears
  (`$034C`–`$034F`) removed.
- **Map `$037` startup:** tests `$030A` instead of `$030B`.
- **Magitek facility (`$112`):** an extra NPC line (vanilla dialogue 1403)
  and a background tile change while `$0068` = 0.
- **Barking dog (`$073`):** a new reaction (surprised pose, sfx 151, vanilla
  line 455) when `$01B2` = 1.
- **Map `$080`:** an extra NPC that repeats vanilla line 1507.
- **Free inn (`$0F5`):** the `$01CC` set/clear moved; the music goes silent.

## Recommendation
- **New content:** nothing has to be ported for it.
- **Celes scene:** keep the vanilla SNES version.
- **`$0127` guards:** nothing to port (no effect while `$0127` is 0).
- **Everything else:** polish; porting it is optional.
