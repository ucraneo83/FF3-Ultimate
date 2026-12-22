"""FF6 Advance changes to existing data tables.

  gba_patches.py make  <snes.sfc> <gba.gba> <out.txt>       diff the ROMs into a patch list
  gba_patches.py apply <rom.sfc> <build.dbg> <patches.txt>  patch a built ROM in place

Patch line: SYMBOL byte_offset old new   (offsets are from the table start;
the old value is checked so a changed table fails loudly instead of silently).
Applied after linking and before the SNES checksum is fixed.
"""
import re
import sys

# symbol, snes (vanilla v1.1) file offset, gba file offset, byte length
TABLES = [
    ("ItemProp", 0x185000, 0x62CC64, 256 * 30),
    ("MagicProp", 0x046AC0, 0x62BC34, 256 * 14),
    ("CharProp", 0x2D7CA0, 0x62ACAC, 64 * 22),
    ("MonsterProp", 0x0F0000, 0x73798A, 384 * 32),
    ("MapProp", 0x2D8F00, 0x6E1880, 415 * 33),
    ("ShortEntrance", 0x1FBF02, 0x735E84, 0x1B9 * 6 + 6),
]

# tables where only these bytes are taken (docs/advance_data_diff.md: the rest of their
# differences are screen adaptations or new content handled elsewhere)
ONLY = {
    # byte 1 = warp/x-zone flags: no Warp in Vector, its inn, shops and pub
    "MapProp": [m * 33 + 1 for m in (0x0F2, 0x0F5, 0x0F6, 0x0F7, 0x0F8, 0x0F9)],
    # one doorway one tile left (the tiles are the same in both games, so this fixes a trigger
    # that sat beside the drawn door): map $046 door x and the arrival x from map $045
    "ShortEntrance": [0x1B5 * 6 + 4, 0x1B9 * 6 + 0],
}

# map graphics tiles Advance redrew: the CAFE signs read PUB (Advance's text calls the place
# "the building with the pub sign"); Vector's arrow beside it is retouched. Tileset id
# (MAP_GFX) and tile numbers. Every other map graphics tile is the same in both games.
SIGN_TILES = [
    (0x07, (119, 120)),             # TOWN_EXT_4: South Figaro and other towns
    (0x0A, (226, 227)),             # TOWN_EXT_6
    (0x2B, (193, 194)),             # ZOZO_EXT_1
    (0x2D, (233, 234, 235, 236)),   # VECTOR_EXT: sign and arrow
]
SNES_MAP_GFX_PTRS = 0x1FDA00        # 3-byte offsets from MapGfx ($DFDB00)
GBA_MAP_GFX = 0x680000              # Advance's copy of the same block, as linear 4bpp tiles,
GBA_MAP_GFX_INSERT = 0xA960 + 105 * 32  # with one tile inserted here (TOWN_EXT_6 tile 105)


def lin2snes(t):
    """a GBA 4bpp tile (2 pixels a byte, left one low) as a SNES 4bpp planar tile"""
    out = bytearray(32)
    for y in range(8):
        for x in range(8):
            b = t[y * 4 + x // 2]
            v = (b >> 4) if x & 1 else (b & 15)
            bit = 0x80 >> x
            if v & 1: out[y * 2] |= bit
            if v & 2: out[y * 2 + 1] |= bit
            if v & 4: out[16 + y * 2] |= bit
            if v & 8: out[16 + y * 2 + 1] |= bit
    return bytes(out)


def sign_patches(s, g):
    lines = []
    for ts, tiles in SIGN_TILES:
        o = SNES_MAP_GFX_PTRS + ts * 3
        base = s[o] | s[o + 1] << 8 | s[o + 2] << 16
        for t in tiles:
            off = base + t * 32
            go = GBA_MAP_GFX + off + (32 if off >= GBA_MAP_GFX_INSERT else 0)
            new = lin2snes(g[go:go + 32])
            old = s[SNES_MAP_GFX_PTRS + 0x100 + off:SNES_MAP_GFX_PTRS + 0x100 + off + 32]
            for i in range(32):
                if old[i] != new[i]:
                    lines.append(f"MapGfx {off + i} {old[i]:02x} {new[i]:02x}")
    return lines


# byte ranges that are not changes: the GBA puts its 3 new spells at magic
# $36-$38 and moves ramuh, ifrit and shiva (unchanged) to $100-$102, while the
# snes keeps the espers at $36+ (summon attack = $36 + esper)
SKIP = {
    "MagicProp": [(0x36 * 14, 0x39 * 14)],
}


def make(snes_path, gba_path, out_path):
    s = open(snes_path, "rb").read()
    g = open(gba_path, "rb").read()
    lines = []
    for sym, so, go, n in TABLES:
        for i in range(n):
            if any(a <= i < b for a, b in SKIP.get(sym, [])):
                continue
            if sym in ONLY and i not in ONLY[sym]:
                continue
            if s[so + i] != g[go + i]:
                lines.append(f"{sym} {i} {s[so + i]:02x} {g[go + i]:02x}")
    lines += sign_patches(s, g)
    open(out_path, "w").write("\n".join(lines) + "\n")
    print(f"{len(lines)} byte patches written to {out_path}")


def symbols(dbg_path, wanted):
    out = {}
    for line in open(dbg_path):
        m = re.search(r'name="(\w+)".*val=0x([0-9A-F]+)', line)
        if m and m.group(1) in wanted and m.group(1) not in out:
            out[m.group(1)] = int(m.group(2), 16)
    return out


def apply(rom_path, dbg_path, patch_path):
    patches = [l.split() for l in open(patch_path) if l.strip() and not l.startswith("#")]
    sym = symbols(dbg_path, {p[0] for p in patches})
    rom = bytearray(open(rom_path, "rb").read())
    for name, off, old, new in patches:
        addr = sym[name] - 0xC00000 + int(off)  # HiROM: C0-FF map the file from 0
        if rom[addr] != int(old, 16):
            sys.exit(f"patch {name}+{off}: expected {old}, found {rom[addr]:02x}")
        rom[addr] = int(new, 16)
    open(rom_path, "wb").write(rom)
    print(f"applied {len(patches)} GBA data patches")


if __name__ == "__main__":
    {"make": make, "apply": apply}[sys.argv[1]](*sys.argv[2:])
