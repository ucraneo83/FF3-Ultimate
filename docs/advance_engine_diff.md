# Advance's engine changes (step 5, started 2026-12-16)

Behaviour Advance changed in the original game's code (battle, field, menus), as opposed
to data tables (docs/advance_data_diff.md) and new content. Each lead must be confirmed
on both systems with the same scripted scene before it is ported.

Sources for the leads: the Final Fantasy Wiki's 60 FF6 bug pages (read through the wiki's
API, 2026-12-16), plus what the port found earlier while comparing captures. TCRF and
StrategyWiki could not be read (one refused, one served text addressed to AI agents).

## Already in the port

| Change | How it was found | In the port |
|---|---|---|
| Evade works (physical evasion uses Evade, not MBlock) | known | BUGFIX_EVADE |
| Magic damage saturates instead of wrapping | step 5, tested on both | BUGFIX_MAGIC_OVERFLOW |
| Vanish no longer removes instant-death immunity | known | BUGFIX_VANISH_DOOM (partial in Advance too) |
| Sketch bug | fixed in SNES 1.1 already | - |
| Kefka's blank special attack (Hit -> Attack in his script) | table comparison | AI script edit |
| Heal Rod throw targets the enemy | table comparison | patch list (item byte) |
| Dash, speed caps in two places | Advance code | ex/dash_ex.asm |
| Field backdrop colour per map | Advance code | ex/backdrop_ex.asm |
| Monster counts in the battle window, instant window switch, inns | captures | various |
| Den landing zone check before the "can't land" test | play | world/init.asm |

## Leads to confirm (not in the port)

| # | Change claimed for Advance | SNES behaviour | Test idea | Status |
|---|---|---|---|---|
| 1 | Magic damage overflow fixed | the base damage over 65,535 wraps to a small number | Ultima, level 55, magic power 255, three monsters: SNES (fix off) 372/400/375, Advance 9999 x3, port (fix on) 9999 x3 | **ported** (BUGFIX_MAGIC_OVERFLOW) |
| 2 | Mantra (Chakra) when confused | confused Sabin targets the enemies and deals HP/0: 65,535 damage | confuse Sabin, use the Blitz | to test |
| 3 | Rippler can miss | Rippler always hits even when it says Miss; Advance adds "Imp-immune means Rippler-immune" | Rippler on a target it misses | to test |
| 4 | Trance with Sleep/Stop/Frozen | Terra stays in Trance for good if she can't act when the gauge ends | Stop on Terra as Trance ends (Quick still works on Advance) | to test |
| 5 | Psycho Cyan (Sky after KO/revive) | Sky counters any physical attack on the field after Cyan was KO'd and revived | Sky, KO, revive, attack | to test (partial fix in Advance) |
| 6 | Banon on a chocobo | garbage sprite (no riding sprite) | ride from the stable SW of Figaro with Banon leading | to test (Advance: Terra's sprite) |
| 7 | Reflected beneficial spell: sprite faces the wrong way | target turns around while the spell plays | Haste reflected off an enemy | to test |
| - | Level reset glitch | - | - | Advance-only bug (US/EU): do not port |
| - | Pincer attack fix | - | - | European Advance only: not in the US ROM |
