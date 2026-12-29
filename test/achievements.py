#!/usr/bin/env python3
"""Every achievement's rule, run in the rom's own code without an emulator: just
short of its condition it must stay locked, at the condition it must unlock and
no other with it, and once unlocked it stays, the condition gone again. The
master unlocks only with all the others. The battle code itself is run up to
the three counters (desperation attacks, Slots, coliseum), and the unlocks go
through a save, a new game and a load.

The conditions are written here from the achievements' texts and the game's
memory map, not read from src/ex/achieve_ex.asm. Method and interpreter
(test/w65.py) from FF5 Ultimate (test/achievements.py there).

Usage: python3 -I test/achievements.py [rom.sfc rom.dbg]
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from w65 import W65, symbols  # noqa: E402

ROMS = [os.path.join(HERE, "..", "build", "en", "rom", "ff6-en." + e) for e in ("sfc", "dbg")]
args = sys.argv[1:] or ROMS
rom, SY = open(args[0], "rb").read(), symbols(args[1])
EX = 0x2000                                 # the extended save block, $31:6000, in save ram
MASTER = 1
COUNT = 27


class Game:
    def __init__(s):
        s.c = W65(rom)
        s.r, s.s = s.c.ram, s.c.sram
        s.s[EX:EX + 2] = b"SX"
        s.s[EX + 0x388] = 4                 # the list's order (ACH_VER)
        s.r[0x1869:0x1969] = b"\xff" * 256  # an empty inventory

    def bits(s, base, *ns):
        for n in ns:
            s.r[base + n // 8] |= 1 << n % 8

    def switch(s, *ns): s.bits(0x1E80, *ns)

    def met(s, *chars): s.bits(0x1EDC, *chars)

    def xbit(s, *ns):
        for n in ns:
            s.s[EX + 0x40 + n // 8] |= 1 << n % 8

    def gil(s, n): s.r[0x1860:0x1863] = n.to_bytes(3, "little")

    def item(s, slot, n):
        s.r[0x1869 + slot], s.r[0x1969 + slot] = n & 255, 1
        if n > 255:
            s.r[0x1E20 + slot // 8] |= 1 << slot % 8

    def map(s, n): s.r[0x1F64:0x1F66] = n.to_bytes(2, "little")

    def slot(s, *reels):
        for x in reels:
            s.c.call(SY["AchSlot_ext"], x=x, M=False, X=True, far=True)

    def desperation(s, *who):
        for k in who:
            s.c.call(SY["AchDesp_ext"], a=0xF0 + k, M=False, X=False, far=True)

    def coliseum(s, wins):
        for _ in range(wins):
            s.c.call(SY["AchColos_ext"], M=False, X=False, far=True)

    def ev(s):
        s.c.call(SY["AchEval_ext"], far=True, sp=0x16FF)      # (the game's stack: from $15ff down)
        return {n for n in range(1, 33) if s.s[EX + 0x380 + (n - 1) // 8] >> (n - 1) % 8 & 1}


def lore(g, n): g.bits(0x1D29, *range(n))
def tools(g, ids):
    for k, i in enumerate(ids):
        g.item(9 * k + 3, i)                # (slots over several 9th-bit bytes)


# Terra 0, Locke 1, Cyan 2, Shadow 3, Edgar 4, Sabin 5, Celes 6, Strago 7,
# Relm 8, Setzer 9, Mog 10, Gau 11, Gogo 12, Umaro 13
TOOLS = range(163, 171)
ODIN, RAIDEN = 11, 12
T = {                                       # n: (at the condition, [just short of it, ...])
    2: (lambda g: g.switch(0x70), [lambda g: g.switch(0x6F, 0x71)]),
    3: (lambda g: g.met(1), [lambda g: g.met(0, 2)]),
    4: (lambda g: g.bits(0x1EDE, *range(14)), [lambda g, k=k: g.bits(0x1EDE, *(set(range(16)) - {k})) for k in range(14)]),
    5: (lambda g: g.switch(0x24, 0x26, 0x27, 0x28), [lambda g, k=k: g.switch(*({0x24, 0x25, 0x26, 0x27, 0x28} - {k})) for k in (0x24, 0x26, 0x27, 0x28)]),
    6: (lambda g: g.met(8), [lambda g: g.met(7, 9)]),
    7: (lambda g: g.met(10), [lambda g: g.met(9, 11)]),
    8: (lambda g: g.met(13), [lambda g: g.met(12, 14)]),
    9: (lambda g: g.met(12), [lambda g: g.met(11, 13)]),
    10: (lambda g: tools(g, TOOLS),
         [lambda g, k=k: tools(g, [i for i in TOOLS if i != k]) for k in TOOLS]
         + [lambda g: tools(g, [*TOOLS][:7] + [0x100 + 170])]),         # (a new item with a tool's low byte)
    11: (lambda g: g.bits(0x1D28, *range(8)), [lambda g: g.bits(0x1D28, *range(7))]),
    12: (lambda g: g.bits(0x1CF7, *range(8)), [lambda g: g.bits(0x1CF7, *range(7))]),
    13: (lambda g: g.bits(0x1D2C, *range(254)), [lambda g: g.bits(0x1D2C, *range(253))]),
    14: (lambda g: g.slot(1, 2, 3, 4, 5, 6),
         [lambda g, k=k: g.slot(*(set(range(8)) - {k})) for k in range(1, 7)]),
    15: (lambda g: lore(g, 24), [lambda g: lore(g, 23)]),
    16: (lambda g: g.desperation(*range(12)),
         [lambda g, k=k: g.desperation(*(set(range(16)) - {k})) for k in range(12)]),
    17: (lambda g: g.switch(0xA4), [lambda g: g.switch(0xA3, 0xA5)]),
    18: (lambda g: g.s.__setitem__(EX + 2, 2), [lambda g: g.s.__setitem__(EX + 2, 1)]),
    19: (lambda g: g.gil(1000000), [lambda g: g.gil(999999), lambda g: g.gil(0x4240)]),
    20: (lambda g: g.bits(0x1E40, *range(206)), [lambda g: g.bits(0x1E40, *range(205))]),
    # what a finished game holds: Raiden, Odin gone (the Ancient Castle turns the one into the other)
    21: (lambda g: g.bits(0x1A69, *(set(range(31)) - {ODIN})),
         [lambda g, k=k: g.bits(0x1A69, *(set(range(32)) - {ODIN, k})) for k in range(31) if k != ODIN]
         + [lambda g, k=k: g.bits(0x1A69, *(set(range(32)) - {RAIDEN, k})) for k in range(31) if k != RAIDEN]),
    22: (lambda g: g.coliseum(10), [lambda g: g.coliseum(9)]),
    23: (lambda g: g.map(394), [lambda g: g.map(393), lambda g: g.map(394 - 256)]),
    24: (lambda g: g.bits(0x1A69, 13), [lambda g: g.bits(0x1A69, 12, 14)]),
    25: (lambda g: g.xbit(8), [lambda g: g.xbit(7, 9)]),
    26: (lambda g: g.switch(0x1E5), [lambda g: g.switch(0x1E4, 0x1E6), lambda g: g.xbit(0x7E)]),
    27: (lambda g: g.xbit(0x5C), [lambda g: g.xbit(0x5B, 0x5D)]),
}


class Stop(Exception):
    pass


def called_from(name):
    """the one place in the battle code that calls a hook"""
    a = SY[name]
    p = bytes([0x22]) + a.to_bytes(3, "little")
    at = rom.find(p)
    if at < 0 or rom.find(p, at + 1) >= 0:
        raise SystemExit(f"{name}: not called exactly once")
    return at


def run_to(g, start, stops, **regs):
    """run the battle code from start until it reaches one of stops; which one"""
    def stop(c):
        raise Stop(c.at)
    g.c.hook = {a: stop for a in stops}
    try:
        g.c.call(start, M=False, X=False, db=0x7E, **regs)
    except Stop as e:
        return e.args[0]
    finally:
        g.c.hook = {}


def battle_hooks(expect):
    """the three counters, fed by the battle code itself"""
    # Fight at low hp, the 1 in 16 roll won: each character's own attack counts
    # (Gau and Umaro have none); not with the roll lost, not with enough hp
    hook = called_from("AchDesp_ext")
    start = rom.rfind(b"\xc0\x08\xb0", 0, hook)
    roll = rom.rfind(b"\x29\x0f\xd0", start, hook)
    normal = 0xC00000 + start + 4 + rom[start + 3]
    desp = SY["DesperationAttack"]
    for who in range(14):
        for low, rand in ((1, 0), (1, 1), (0, 0)):
            g, y = Game(), 2
            g.r[0x3A3F], g.r[0x3EE5 + y], g.r[0xB9], g.r[0x3018 + y], g.r[0x3ED8 + y] = 3, low << 1, 1, 2, who
            jsr = 0xC00000 + roll - 3                       # (the random number)
            def lucky(c, rand=rand, jsr=jsr):
                c.a, c.pc = c.a & 0xFF00 | rand, jsr + 3 & 0xFFFF
            def stop(c):
                raise Stop(c.at)
            g.c.hook = {jsr: lucky, desp: stop, normal: stop}
            try:
                g.c.call(0xC00000 + start, y=y, M=False, X=False, db=0x7E)
                end = None
            except Stop as e:
                end = e.args[0]
            g.c.hook = {}
            want = low and rand == 0 and who not in (11, 13)
            seen = int.from_bytes(g.s[EX + 0x385:EX + 0x387], "little")
            bit = 1 << (11 if who == 12 else who)
            expect(end == (desp if want else normal) and seen == (bit if want else 0),
                   f"desperation: character {who}, low hp {low}, roll {rand}: {seen:03x}")
    # the reels' result, as Slot's command gets it
    hook = called_from("AchSlot_ext")
    for reels in range(8):
        g = Game()
        cmd = rom[hook - 6]
        run_to(g, 0xC00000 + hook - 7, [0xC00000 + hook + 4], a=reels << 8 | cmd)
        expect(g.s[EX + 0x384] == (1 << reels - 1 if 1 <= reels <= 6 else 0), f"slots: result {reels}")
    # a won battle counts only in the coliseum
    hook = called_from("AchColos_ext")
    for col in (0, 1):
        g = Game()
        g.r[0x3A97] = col
        run_to(g, 0xC00000 + hook - 5, [0xC00000 + hook + 4, 0xC00000 + hook + rom[hook - 1]])
        expect(g.s[EX + 0x387] == col, f"coliseum: counted wrong with $3a97 = {col}")


def save_load(expect):
    """unlocks and counters come back with their own save file, and only there"""
    g = Game()
    full = bytes(range(1, 10))
    g.s[EX + 0x380:EX + 0x389] = full
    g.s[0x1FF0] = 2                         # saved in slot 2
    g.c.call(SY["SaveExSave_ext"], far=True)
    g.c.call(SY["SaveExNewGame_ext"], far=True)
    expect(not any(g.s[EX + 0x380:EX + 0x389]), "a new game keeps the last one's unlocks")
    for slot in (1, 2, 3):
        g.c.call(SY["SaveExLoad_ext"], a=slot, M=False, X=False, far=True)
        expect(g.s[EX + 0x380:EX + 0x389] == (full if slot == 2 else bytes(9)), f"load of slot {slot}")


# unlocked together, rightly: all Magicite includes Bahamut (Deathgaze's)
# the World of Ruin comes after the last Ultros fight
WITH = {17: {23}, 21: {24}}
# other ways to the same: Odin kept; the tools side by side in the bag; more wins than the counter holds
ALSO = [(21, lambda g: g.bits(0x1A69, *(set(range(31)) - {RAIDEN}))),
        (10, lambda g: [g.item(k, i) for k, i in enumerate(TOOLS)]),
        (22, lambda g: g.coliseum(300))]


def main():
    bad, tests = [], 0
    def expect(ok, text):
        nonlocal tests
        tests += 1
        if not ok:
            bad.append(text)
    if sorted(T) != list(range(2, COUNT + 1)):
        raise SystemExit("not every achievement has a rule here")
    expect(Game().ev() == set(), "unlocked in an empty game")
    for n, (yes, shorts) in sorted(T.items()):
        g = Game()
        yes(g)
        got = g.ev()
        expect(n in got, f"{n}: locked at its condition")
        expect(got - {n} == WITH.get(n, set()), f"{n}: others with it {sorted(got - {n})}")
        # the condition gone again: work ram cleared, the block's own progress too
        g.r[:0x2000] = bytes(0x2000)
        g.s[EX + 2] = 0
        g.s[EX + 0x40:EX + 0x50] = bytes(16)
        g.s[EX + 0x384:EX + 0x388] = bytes(4)
        expect(n in g.ev(), f"{n}: lost when its condition goes away")
        for k, no in enumerate(shorts):
            g = Game()
            no(g)
            expect(n not in g.ev(), f"{n}: unlocked just short of its condition (case {k + 1})")
    for n, yes in ALSO:
        g = Game()
        yes(g)
        expect(n in g.ev(), f"{n}: locked at its other condition")
    # a list in another order (an old test build's) is worked out again
    g = Game()
    g.s[EX + 0x388] = 3
    g.s[EX + 0x380:EX + 0x385] = bytes([0xFE, 0xFF, 0xFF, 0x07, 0x3F])
    T[19][0](g)
    expect(g.ev() == {19} and g.s[EX + 0x388] == 4 and not g.s[EX + 0x384], "old order kept")
    # the check writes nothing else in the save ram, and gives the stack and direct page back
    g = Game()
    T[13][0](g)
    before = bytes(g.s)
    g.ev()
    after = bytes(g.s)
    expect([i for i in range(len(after)) if after[i] != before[i]] == [EX + 0x381], "save ram written")
    expect(g.c.dp == 0, "direct page changed")
    # the master: with all the others, not with one missing, whichever it is
    for miss in [None, *range(2, COUNT + 1)]:
        g = Game()
        v = sum(1 << n - 1 for n in range(2, COUNT + 1) if n != miss)
        g.s[EX + 0x380:EX + 0x384] = v.to_bytes(4, "little")
        expect((MASTER in g.ev()) == (miss is None), f"1: master wrong without {miss}")
    # a block that is not valid stays untouched
    g = Game()
    g.s[EX:EX + 2] = b"\0\0"
    T[19][0](g)
    expect(not g.ev(), "unlocked in an invalid save block")
    battle_hooks(expect)
    save_load(expect)
    for b in bad:
        print("FAIL ", b)
    print(f"{COUNT} achievements, {tests} tests, {len(bad)} failed")
    return bool(bad)


if __name__ == "__main__":
    sys.exit(main())
