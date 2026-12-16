"""Convert the FF6 Advance graphics of the new monsters ($180-$1A6) for the SNES build.

GBA layout (FF6 Advance USA):
  0x6E7000  u16 entry count, u16 palette offset (from 0x6E7004)
  0x6E7004  6-byte entries: u16 gfx offset/16 from 0x58FF64,
            u16 palette field (bit 0 = 16x16 stencil, bit 1 = 8 colours,
            bits 4-15 = palette byte offset), u16 stencil offset from 0x6EAA90
  Entries 0-383 = SNES monsters, 384-415 = espers/special (as on SNES),
  415-419 = pictures of the new espers (Leviathan, Diabolos, Cactuar,
  Gilgamesh, Gilgamesh's companion: the index their summon init routines
  load), 420+ = new monsters
  ($180 + k -> entry 420 + k).
  Port: new monsters at entries 416+ (as $180 + k), then the four esper
  pictures at 455-459 (summon animations, ex/genju_anim_ex.asm).
  Tiles are 4bpp linear; large stencils are 16 little-endian halfwords
  (bytes swapped vs SNES); palettes are brightened per channel.

Writes:
  assets/gfx/monster_gfx_ex/*.4bpp / advance.pal / advance_large.stn (not in git)
  assets/data/advance/monster_gfx_advance.inc (references only, no ripped data)

Usage: python3 tools/gba_monster_gfx.py <vanilla snes.sfc> <ff6 advance.gba>
"""
import os
import re
import struct
import sys
from collections import Counter, defaultdict

s = open(sys.argv[1], "rb").read()
g = open(sys.argv[2], "rb").read()

GP, PAL, STN_HDR, GFX = 0x127000, 0x127820, 0x12A820, 0x297000      # SNES file offsets
GT, GSTN, GBASE = 0x6E7004, 0x6EAA90, 0x58FF64                      # GBA
GPAL = GT + struct.unpack_from("<H", g, 0x6E7002)[0]
N_OLD, N_NEW, FIRST = 384, 39, 0x180
GBA_NEW = 420
ASSET_DIR = "assets/gfx/monster_gfx_ex"
INC = "assets/data/advance/monster_gfx_advance.inc"
EX_BASE = 0x7000          # gfx ids >= this are tile indices into MonsterGfxEx
ESPER_PICS = [("LEVIATHAN_PIC", 415), ("DIABOLOS_PIC", 416), ("CACTUAR_PIC", 417),
              ("GILGAMESH_PIC", 418), ("ENKIDU_PIC", 419)]   # 419: Gilgamesh's companion
ESPER_PIC_FIRST = 0x1A0 + 39    # port monster gfx entries 455-459 (after the new monsters)

# ---------------------------------------------------------------- names
names = {}
for line in open("src/common/const.inc"):
    m = re.match(r"\s+([A-Z0-9_]+)\s+;= \$0(1[89aA][0-9a-fA-F])\b", line)
    if m and FIRST <= int(m.group(2), 16) < FIRST + N_NEW:
        names.setdefault(int(m.group(2), 16), m.group(1))
assert len(names) == N_NEW, f"found {len(names)} monster names"

# ---------------------------------------------------------------- SNES tables
def snes_entry(i):
    w0 = struct.unpack_from("<H", s, GP + i * 5)[0]
    p = struct.unpack_from(">H", s, GP + i * 5 + 2)[0]
    return w0, p, s[GP + i * 5 + 4]

def gba_entry(i):
    return struct.unpack_from("<HHH", g, GT + i * 6)

sm, lg = struct.unpack_from("<HH", s, STN_HDR)
src = open("src/gfx/monster_gfx.asm").read()
n_small = (lg - sm) // 8
n_large = len(re.findall(r"\.incbin", src.split("MonsterStencilLarge:")[1].split(".segment")[0]))
small = [s[0x120000 + sm + i * 8: 0x120000 + sm + i * 8 + 8] for i in range(n_small)]
large = [s[0x120000 + lg + i * 32: 0x120000 + lg + i * 32 + 32] for i in range(n_large)]

def gba_stencil(gp, gs):
    if gp & 1:
        raw = g[GSTN + gs: GSTN + gs + 32]
        return bytes(raw[i ^ 1] for i in range(32))    # halfwords -> SNES byte order
    return g[GSTN + gs: GSTN + gs + 8]

def gba_pal(gp):
    return g[GPAL + (gp & ~15): GPAL + (gp & ~15) + 32]

# ---------------------------------------------------------------- palette curve
fwd = [defaultdict(Counter) for _ in range(3)]
gfx_owner, pal_owner = {}, {}
for m in range(N_OLD - 1, -1, -1):
    w0, p, st = snes_entry(m)
    gg, gp, gs = gba_entry(m)
    gfx_owner[gg] = m
    pal_owner[gba_pal(gp)[:16 if gp & 2 else 32]] = m
    sp = s[PAL + (p & 0x3ff) * 16:][:16 if w0 & 0x8000 else 32]
    gpb = gba_pal(gp)
    for c in range(2, len(sp) // 2):
        a, b = struct.unpack_from("<H", sp, c * 2)[0], struct.unpack_from("<H", gpb, c * 2)[0]
        for k in range(3):
            fwd[k][(a >> 5 * k) & 31][(b >> 5 * k) & 31] += 1
inv = []
for k in range(3):
    f = {v: c.most_common(1)[0][0] for v, c in fwd[k].items()}
    table = []
    for v in range(32):
        best = min(abs(f[x] - v) for x in f)
        cands = [x for x in f if abs(f[x] - v) == best]
        table.append(round(sum(cands) / len(cands)))
    inv.append(table)

def unbrighten(pal):
    out = bytearray()
    for c in range(len(pal) // 2):
        v = struct.unpack_from("<H", pal, c * 2)[0]
        r = 0 if c == 0 else sum(inv[k][(v >> 5 * k) & 31] << 5 * k for k in range(3))
        out += struct.pack("<H", v if c == 0 else r)
    return bytes(out)

# ---------------------------------------------------------------- tiles
def gba_to_snes_tile(t):
    out = bytearray(32)
    for y in range(8):
        for x in range(8):
            px = (t[y * 4 + x // 2] >> (4 * (x & 1))) & 15
            b = 7 - x
            out[y * 2] |= (px & 1) << b
            out[y * 2 + 1] |= ((px >> 1) & 1) << b
            out[16 + y * 2] |= ((px >> 2) & 1) << b
            out[16 + y * 2 + 1] |= ((px >> 3) & 1) << b
    return bytes(out)

# ---------------------------------------------------------------- convert
os.makedirs(ASSET_DIR, exist_ok=True)
new_pals, new_large, new_small, new_gfx = [], [], [], {}     # new_gfx: gba gfx offset -> (label, file, tiles)
rows, report = [], []
# the new monsters, then the pictures of the four new espers (GBA entries
# 415-418, loaded by their summon animations: port entries ESPER_PIC_FIRST+)
JOBS = [(FIRST + k, names[FIRST + k], GBA_NEW + k) for k in range(N_NEW)] + \
       [(ESPER_PIC_FIRST + j, n, gi) for j, (n, gi) in enumerate(ESPER_PICS)]
for mon, name, gidx in JOBS:
    gg, gp, gs = gba_entry(gidx)
    big = gp & 1
    stn = gba_stencil(gp, gs)
    ntiles = sum(bin(b).count("1") for b in stn)

    # graphics
    if gg in gfx_owner:
        owner = gfx_owner[gg]
        w0, p, st = snes_entry(owner)
        gfx_expr = f"${w0:04x}"
        gfx_note = f"sprite of monster ${owner:03x}"
        # the SNES tiles are laid out for the owner's SNES stencil; GBA re-laid some
        # of these sprites ($009, $117) and its recolours use the new GBA layout
        snes_big = bool(p & 0x8000)
        snes_stn = large[st] if snes_big else small[st]
        if snes_stn != stn:
            big, stn = snes_big, snes_stn
            ntiles = sum(bin(b).count("1") for b in stn)
            gfx_note += " (SNES layout)"
    else:
        if gg not in new_gfx:
            label = name.lower()
            data = b"".join(gba_to_snes_tile(g[GBASE + gg * 16 + i * 32:][:32]) for i in range(ntiles))
            open(f"{ASSET_DIR}/{label}.4bpp", "wb").write(data)
            new_gfx[gg] = (label, ntiles)
        label = new_gfx[gg][0]
        gfx_expr = f"${EX_BASE:04x} + ((MonsterGfxEx_{label} - MonsterGfxEx) >> 5)"
        gfx_note = "new sprite"

    # palette
    gpal = gba_pal(gp)[:16 if gp & 2 else 32]
    if gpal in pal_owner:
        owner = pal_owner[gpal]
        pal_expr = f"${snes_entry(owner)[1] & 0x3ff:03x}"
        pal_note = f"palette of ${owner:03x}"
    else:
        conv = unbrighten(gba_pal(gp))
        if conv not in new_pals:
            new_pals.append(conv)
        pal_expr = f"((MonsterPalEx - MonsterPal) >> 4) + {new_pals.index(conv) * 2}"
        pal_note = "new palette"

    # stencil
    lst = large if big else small
    if stn in lst:
        stn_expr = f"${lst.index(stn):02x}"
    else:
        if big:
            if stn not in new_large:
                new_large.append(stn)
            stn_expr = f"((MonsterStencilLargeEx - MonsterStencilLarge) >> 5) + {new_large.index(stn)}"
        else:
            # small ones go right after the SNES small list (MonsterStencilSmallEx in monster_gfx.asm)
            if stn not in new_small:
                new_small.append(stn)
            stn_expr = f"((MonsterStencilSmallEx - MonsterStencilSmall) >> 3) + {new_small.index(stn)}"
    rows.append(f"        monster_gfx_prop_ex {gfx_expr}, {16 if big else 8}, {pal_expr}, {stn_expr}"
                f"    ; ${mon:03x} {name}: {gfx_note}, {pal_note}")
    report.append(f"${mon:03x} {name:15s} {gfx_note:22s} {pal_note:18s} {'large' if big else 'small'} {ntiles} tiles")

open(f"{ASSET_DIR}/advance.pal", "wb").write(b"".join(new_pals))
open(f"{ASSET_DIR}/advance_large.stn", "wb").write(b"".join(new_large))
open(f"{ASSET_DIR}/advance_small.stn", "wb").write(b"".join(new_small))
assert n_small + len(new_small) <= 256 and n_large + len(new_large) <= 256

out = [
    "; generated by tools/gba_monster_gfx.py -- graphics of the FF6 Advance monsters $180-$1a6",
    "; (palettes are converted from the GBA's brightened colours back to SNES levels)",
    "",
    "; ------------------------------------------------------------------------------",
    "",
    ".segment \"monster_pal\"",
    "",
    "MonsterPalEx:",
    f"        .incbin \"{ASSET_DIR}/advance.pal\"      ; {len(new_pals)} palettes",
    "",
    "; ------------------------------------------------------------------------------",
    "",
    ".segment \"monster_stencil\"",
    "",
    "MonsterStencilLargeEx:",
    f"        .incbin \"{ASSET_DIR}/advance_large.stn\"      ; {len(new_large)} large stencils",
    "",
    "; ------------------------------------------------------------------------------",
    "",
    "; new sprites: ids $7000+ are 32-byte tile indices from MonsterGfxEx",
    "; (see AddMonsterGfxOffset_ext; this segment must not cross a bank)",
    ".segment \"monster_gfx_ex\"",
    "",
    "MonsterGfxEx:",
]
for gg, (label, nt) in new_gfx.items():
    out.append(f"MonsterGfxEx_{label}:")
    out.append(f"        .incbin \"{ASSET_DIR}/{label}.4bpp\"      ; {nt} tiles")
out += [
    "MonsterGfxExEnd:",
    "",
    "; ids $7000 + tile index (12 bits): the block must stay in one bank (cfg: own bank)",
    ".assert MonsterGfxExEnd - MonsterGfxEx <= $10000, error, \"MonsterGfxEx too large\"",
    "",
    "; ------------------------------------------------------------------------------",
    "",
    ".macro monster_gfx_prop_ex gfx, size, pal, stencil",
    "        .word   gfx",
    "        .if size = 16",
    "                .dbyt   (pal) | $8000",
    "        .else",
    "                .dbyt   pal",
    "        .endif",
    "        .byte   stencil",
    ".endmac",
    "",
    ".segment \"monster_gfx_prop\"",
    "",
] + rows + ["", ".delmac monster_gfx_prop_ex", ""]
open(INC, "w").write("\n".join(out))
print("\n".join(report))
print(f"{len(new_gfx)} new sprites, {len(new_pals)} new palettes, {len(new_small)} new small and {len(new_large)} new large stencils")
