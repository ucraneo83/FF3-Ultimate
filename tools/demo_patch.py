#!/usr/bin/env python3
"""Turn a DEMO=1 build into the play-test ROM (patched in place):
  - Terra, Locke, Cyan and Edgar start much tougher;
  - 12 FF6 Advance formations with new monsters (copied from the user's GBA ROM
    into unused SNES formations) become the random battles of the new maps.

Usage: python3 -I tools/demo_patch.py <rom.sfc> <build.dbg> <ff6a.gba>
Then run PYTHONPATH=tools/romtools python3 tools/fix_checksum.py <rom.sfc>.
"""
import re
import struct
import sys

SLOTS = range(0x233, 0x23F)          # empty SNES formations
FORMATIONS = [0x263, 0x266, 0x26C, 0x26D,   0x26F, 0x270, 0x272, 0x274,
              0x27C, 0x27D, 0x281, 0x252]
GROUPS = (99, 100, 101)              # empty random battle groups
GBA_MONSTERS, GBA_PROP = 0x61C33C, 0x61B928
MAPS = {0x1A0: 0, 0x1A1: 0, 0x1A2: 1, 0x1A3: 1, 0x1A4: 1, 0x1A5: 1,
        0x1A6: 2, 0x1A8: 2, 0x1A9: 2, 0x1AA: 2, 0x1AE: 2}


def main():
    rom_path, dbg, gba = sys.argv[1:]
    sym = {}
    for line in open(dbg):
        m = re.search(r'name="(BattleMonsters|BattleProp|RandBattleGroup|SubBattleGroup|CharProp|LevelUpHP)"'
                      r'.*?val=0x([0-9A-F]+).*type=lab', line)
        if m:
            sym[m[1]] = int(m[2], 16) - 0xC00000
    r = bytearray(open(rom_path, "rb").read())
    g = open(gba, "rb").read()
    for slot, f in zip(SLOTS, FORMATIONS):
        o = sym["BattleMonsters"] + 15 * slot
        assert r[o + 1] & 0x3F == 0, f"formation {slot:#x} is not empty"
        r[o:o + 15] = g[GBA_MONSTERS + 15 * f:GBA_MONSTERS + 15 * f + 15]
        o = sym["BattleProp"] + 4 * slot
        r[o:o + 4] = g[GBA_PROP + 4 * f:GBA_PROP + 4 * f + 4]
    slots = list(SLOTS)
    for k, group in enumerate(GROUPS):
        o = sym["RandBattleGroup"] + 8 * group
        assert r[o:o + 8] in (bytes(8), b"\xff" * 8)
        r[o:o + 8] = struct.pack("<4H", *slots[4 * k:4 * k + 4])
    for m, k in MAPS.items():
        r[sym["SubBattleGroup"] + m] = GROUPS[k]
    for c in (0, 1, 2, 4):
        o = sym["CharProp"] + 22 * c
        r[o], r[o + 1] = 255, 150                       # base hp, mp
        r[o + 6], r[o + 9] = 120, 100                   # strength, magic
        r[o + 11], r[o + 12] = 220, 200                 # defense, magic defense
    r[sym["LevelUpHP"]:sym["LevelUpHP"] + 40] = bytes([255]) * 40   # big early level-up HP gains
    open(rom_path, "wb").write(r)
    print(f"demo patch: {len(FORMATIONS)} formations, {len(MAPS)} maps")


if __name__ == "__main__":
    main()
