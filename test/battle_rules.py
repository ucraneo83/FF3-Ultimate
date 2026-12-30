#!/usr/bin/env python3
"""The battle rules Advance changed, each run in the rom's own code without an
emulator (test/w65.py), on a case where the original SNES game does something
else. The expected results are worked out here, not read from the source.

They were found, and all the other battle routines checked, by running the
port's and Advance's code on the same random battles (docs/advance_engine_diff.md);
that needs the Advance ROM, this does not.

Usage: python3 -I test/battle_rules.py [rom.sfc rom.dbg] [--original]
  --original   the roms are the untouched SNES game's: every rule must fail there
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from w65 import W65, symbols  # noqa: E402

args = [a for a in sys.argv[1:] if a != "--original"]
ROMS = args or [os.path.join(HERE, "..", "build", "en", "rom", "ff6-en." + e) for e in ("sfc", "dbg")]
rom, SY = open(ROMS[0], "rb").read(), symbols(ROMS[1])
CHAR, MONSTER = 2, 10                       # slot * 2: the second character, the second monster
PRESENT = {0x3018 + 2 * k: 1 << k & 255 for k in range(10)} | {0x3019 + 2 * k: 1 << k >> 8 for k in range(10)}


def run(name, ram, x=0, y=0, a=0):
    """one battle routine; ram: {address: byte}; its machine afterwards"""
    c = W65(rom)
    for k in (0x331C, 0x3330):              # immune to nothing (bits are 0 if immune)
        c.ram[k:k + 20] = b"\xff" * 20
    c.ram[0x32E0:0x32F4] = b"\xff" * 20
    c.ram[0x33D0:0x33F8] = b"\xff" * 40
    c.ram[0x3414] = 0xFF
    c.ram[0x3EC9] = 1
    for k, v in (PRESENT | ram).items():
        c.ram[k] = v
    c.call(SY[name], a=a, x=x, y=y, M=False, X=False, db=0x7E, sp=0x16FF)
    return c


def word(c, a): return c.ram[a] | c.ram[a + 1] << 8


def magic(level, power, stat):
    return word(run("CalcMagicDmg", {0x11AF: level, 0x11A6: power, 0x11AE: stat}), 0x11B0)


def magic_damage():
    """4 x power + level x magic x power / 32; the product keeps to 21 bits, the sum to 16"""
    ok = magic(50, 60, 40) == 4 * 60 + 50 * 40 * 60 // 32
    over = 99 * 255 * 255
    return ok, magic(99, 255, 255) == min(65535, 4 * 255 + ((0x1F0000 | over & 0xFFFF) >> 5))


def physical_damage():
    """a monster: level x level x (4 x power + vigor) / 256, the first product at most 65535"""
    # ($b3 bit 6: no Gauntlet)
    def dmg(level, power, vigor):
        return word(run("CalcDmg", {0x11A2: 1, 0x11AF: level, 0x11A6: power, 0x11AE: vigor, 0xB3: 0x40}, x=MONSTER), 0x11B0)
    return dmg(40, 30, 50) == 40 * (40 * 170) >> 8, dmg(99, 200, 128) == 99 * 65535 >> 8


def hit(ram, rand=0):
    return not run("CheckHit", {0x11A8: 150, 0xBE: rand, 0x3B54 + MONSTER: 255, 0x3B55 + MONSTER: 255} | ram, x=CHAR, y=MONSTER).C


def evade():
    """a physical attack is dodged with Evade, magic with Magic Evade (kept as 255 - 2 x evade + 1)"""
    def dodged(phys, mag, kind):
        return any(not hit({0x11A2: kind, 0x3B54 + MONSTER: phys, 0x3B55 + MONSTER: mag}, r) for r in range(0, 256, 9))
    return dodged(255, 1, 0) and not dodged(1, 255, 0), dodged(1, 255, 1) and not dodged(255, 1, 1)


def vanish_doom():
    """instant death on a vanished target that is protected from it misses, and ends Vanish"""
    v = {0xB3: 0x80, 0x3EE4 + MONSTER: 0x10, 0x11A2: 2}
    c = run("CheckHit", v | {0x11A8: 150, 0x3B55 + MONSTER: 255, 0x3AA1 + MONSTER: 4}, x=CHAR, y=MONSTER)
    return hit(v), c.C and c.ram[0x3DFC + MONSTER] & 0x10


def imp_miss():
    """an attack that inflicts Imp misses whoever is immune to it"""
    return hit({0x11AA: 0x20}), not hit({0x11AA: 0x20, 0x331C + MONSTER: 0xDF})


def effect(n, ram, x, y): return run("DoTargetEffect", {0x11A9: 2 * n} | ram, x=x, y=y)


def undead_doom():
    """Doom revives an undead character, but does nothing to one protected from instant death"""
    r = {0x3C95 + CHAR: 0x80, 0x3C1C + CHAR: 100, 0x3BF4 + CHAR: 7}
    return word(effect(53, r, MONSTER, CHAR), 0x3BF4 + CHAR) == 100, \
        word(effect(53, r | {0x3AA1 + CHAR: 4}, MONSTER, CHAR), 0x3BF4 + CHAR) == 7


def banish():
    """X-Zone and the like: no counterattack; a monster also loses Reraise and is no target any more"""
    c = effect(35, {0x341A: 1, 0x3EF9 + MONSTER: 0x84}, CHAR, MONSTER)
    gone = SY.get("w7e2f4c", 0x2F4C) & 0xFFFF
    return c.ram[0x341A] == 0, c.ram[0x3EF9 + MONSTER] == 0x80 and c.ram[gone + 1] == PRESENT[0x3019 + MONSTER] | 0 \
        and c.ram[gone] == PRESENT[0x3018 + MONSTER]


def air_anchor():
    """Air Anchor uses the same code, its target stays (this holds in every version)"""
    c = effect(87, {0x341A: 1, 0x3EF9 + MONSTER: 0x84}, CHAR, MONSTER)
    return c.ram[0x341A] == 0 and c.ram[0x3EF9 + MONSTER] == 0x84, None


def sky_ko():
    """a character who dies loses Sky"""
    c = run("_c246a9", {0x3E4C + CHAR: 0x81}, y=CHAR)
    return c.ram[0x3E4C + CHAR] & 0x80, not c.ram[0x3E4C + CHAR] & 1


def frozen():
    """when Frozen wears off, the pending action flag goes with it"""
    r = lambda n: run("_c25b06", {0x3F0D + CHAR: n, 0x3AA0 + CHAR: 0x21}, x=CHAR).ram[0x3AA0 + CHAR]
    return r(9) == 0x21, r(1) == 1


def trance():
    """Trance ends when its counter is used up, but not while the character is stopped"""
    morph = lambda st: run("DecMorphCounter", {0x3F30: 1, 0x3F32: 8, 0x3EE2: CHAR, 0x3EF8 + CHAR: st, 0x32CC + CHAR: 255, 0x32CD + CHAR: 255,
                                               0x3EE4 + CHAR: 0} | {0x3184 + k: 255 for k in range(0x80)}, x=CHAR).ram[0x3EE2]
    return morph(0) == 255, morph(0x10) == CHAR


def drain():
    """who drains with a weapon is not marked as attacked by the target (no free counterattack)"""
    r = lambda kind: run("CalcMaxDmg", {0x11A2: kind, 0x11A4: 2, 0x3A82: 255, 0x3A83: 255, 0xF0: 50, 0x3BF4 + MONSTER: 200, 0x3C1C + CHAR: 200,
                                        0x3BF4 + CHAR: 9, 0x32E0 + CHAR: 0x7F}, x=CHAR, y=MONSTER)
    return word(r(1), 0x33D0 + MONSTER) == 50, r(1).ram[0x32E0 + CHAR] == MONSTER // 2


RULES = [magic_damage, physical_damage, evade, vanish_doom, imp_miss, undead_doom, banish, air_anchor, sky_ko, frozen, trance, drain]


def main():
    original, bad = "--original" in sys.argv, 0
    for f in RULES:
        plain, changed = f()                # (same in both games, Advance's rule)
        ok = bool(plain) and (changed is None or bool(changed) != original)
        bad += not ok
        if not ok or original:
            print("ok   " if ok else "FAIL ", f.__name__, "- plain case", bool(plain), "- Advance's rule", changed if changed is None else bool(changed))
    print(f"{len(RULES)} battle rules, {bad} failed")
    return bool(bad)


if __name__ == "__main__":
    sys.exit(main())
