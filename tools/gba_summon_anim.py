#!/usr/bin/env python3
"""FF6 Advance summon animations of the new espers, from the user's own GBA ROM.

Advance's battle animation engine is the SNES one (recompiled 65816), with its
data moved and some new commands. This copies the animation of an esper into
the SNES build:

  scripts.inc     its animation scripts and the shared routines they call,
                  relocated (address operands become labels); the scripts get
                  the ids Advance gives them ($28A+, unused on the SNES)
  gfx_prop.bin    frame records (6 bytes) of those script ids, appended to
                  AttackGfxProp; their tilesets must equal vanilla (checked:
                  Advance's are vanilla once its tile numbering is applied)
  frames.bin      Advance's new frame layouts (2948 up to the last one used),
                  AttackAnimFramesEx; frames_ptrs.inc their pointers + the end
  bg3_<n>.2bpp    bg3 animation tiles loaded by the esper's init routine: Advance
                  loads 128 GBA 4bpp tiles over its bg3 animation tiles; the
                  SNES bg3 is 2bpp, so colours above 3 are mapped to the
                  nearest of colours 1-3 (the wave crest; the sea is exact)
  bg3_<n>.pal     its 16 colours (palette 1: bg3 palette 4 = colours 0-3)

The GBA tables are checked against the vanilla data first (check_tables).
Not in git (data from the GBA ROM). docs: build/p8/esper_anim_notes.md.

Usage: python3 -I tools/gba_summon_anim.py <vanilla snes.sfc> <ff6 advance.gba>
"""
import os
import struct
import sys

V = open(sys.argv[1], "rb").read()
G = open(sys.argv[2], "rb").read()
OUT = "assets/data/btlgfx/summon_ex"

# GBA offsets (FF6 Advance USA)
G_SCRIPT_BASE = 0x620000        # scripts: 16-bit addresses inside this block
G_SCRIPT_PTRS = 0x6207B2          # (verified: 396 of 648 vanilla scripts identical)
G_GFX_PROP = 0x63E81B
G_ANIM_PROP = 0x98A20           # animation entries, 15 bytes (14 as on the SNES + 1)
G_FRAMES_EX = 0x670000          # new frame layouts 2948+ (header at 0x67E000)
G_FRAMES_EX_DATA = 0x67E008
G_FRAMES_EX_PTRS = 0x67EED2
G_TILESETS_3BPP = 0x750000
G_TILESETS_2BPP = 0x64C244
G_TILES = 0x650858              # 4bpp linear copies of the 3bpp attack tiles (GBA numbering)

# SNES (vanilla) offsets
V_SCRIPTS = 0x100000            # d0/0000
V_SCRIPT_PTRS = 0x11EAD8        # d1/ead8
V_GFX_PROP = 0x14D000           # d4/d000
V_ANIM_PROP = 0x107FB2          # d0/7fb2
V_TILESETS_3BPP = 0x120000
V_TILESETS_2BPP = 0x12C000
V_TILES_3BPP = 0x130000
V_TILES_3BPP_COUNT = 0x1CA00 // 24
V_PALETTES = 0x126000           # d2/6000: attack palettes, 8 colours

FIRST_FRAME_EX = 2948

# script command lengths ($80 sub-commands by second byte); others by table
LEN_MAIN = {
    0x80: None, 0x81: 3, 0x82: 3, 0x83: 2, 0x84: 2, 0x85: 1, 0x86: 2, 0x87: 2,
    0x88: 2, 0x89: 2, 0x8a: 1, 0x8b: 2, 0x8c: 1, 0x8d: 3, 0x8e: 2, 0x8f: 2, 0x90: 2,
    0x91: 1, 0x92: 3, 0x93: 2, 0x94: 1, 0x95: 1, 0x96: 3, 0x97: 2, 0x98: 3,
    0x99: 2, 0x9a: 1, 0x9b: 2, 0x9c: 2, 0x9e: 3, 0x9f: 2, 0xa0: 3, 0xa1: 3,
    0xa2: 2, 0xa3: 3, 0xa4: 3, 0xa5: 8, 0xa6: 4, 0xa7: 1, 0xa8: 1, 0xa9: 3,
    0xaa: 2, 0xab: 2, 0xac: 3, 0xad: 2, 0xae: 2, 0xaf: 2, 0xb0: 2, 0xb1: 2,
    0xb2: 2, 0xb3: 2, 0xb4: 2, 0xb5: 2, 0xb6: 2, 0xb7: 2, 0xb8: 2, 0xb9: 2,
    0xba: 2, 0xbb: 2, 0xbc: 2, 0xbd: 2, 0xbe: 2, 0xbf: 3, 0xc0: 1, 0xc1: 3,
    0xc2: 2, 0xc3: 1, 0xc4: 2, 0xc5: None, 0xc6: 3, 0xc7: 2, 0xc8: 2, 0xc9: 2,
    0xca: 2, 0xcb: 2, 0xcc: 2, 0xcd: 2, 0xce: 2, 0xcf: 2, 0xd0: 2, 0xd1: 2,
    0xd2: 3, 0xd3: 1, 0xd4: 4, 0xd5: 2, 0xd6: 3, 0xd7: 2, 0xd8: 4, 0xd9: 2,
    0xda: 3, 0xdb: 2, 0xdc: 1, 0xdd: 5, 0xde: 1, 0xdf: 1, 0xe0: 5, 0xe1: 2,
    0xe2: 3, 0xe3: 3, 0xe4: 1, 0xe5: 4, 0xe6: 4, 0xe7: 1, 0xe8: 3, 0xe9: 3,
    0xea: 2, 0xeb: 17, 0xec: 2, 0xed: 3, 0xee: 2, 0xef: 3, 0xf0: 11, 0xf1: 2,
    0xf2: 1, 0xf3: 11, 0xf4: 2, 0xf6: 1, 0xf7: 2, 0xf8: 5, 0xf9: 4, 0xfa: 3,
    0xfb: 2, 0xfc: 2, 0xfd: 2, 0xfe: 2, 0xff: 1,
}
# $80/xx lengths (including $80 and the sub-command); new Advance ones too
LEN_80 = {s: 2 for s in range(0xad)}
LEN_80.update({
    0x1a: 3, 0x26: 3, 0x27: 3, 0x28: 3, 0x29: 3, 0x2b: 3, 0x2c: 3, 0x2d: 8,
    0x2e: 4, 0x31: 3, 0x32: None, 0x33: 3, 0x39: 3, 0x3a: 3, 0x3e: 3, 0x40: 3,
    0x41: 6, 0x42: 3, 0x43: 3, 0x45: 3, 0x46: 3, 0x47: 3, 0x4b: 3, 0x50: 3,
    0x51: 3, 0x55: 3, 0x57: 3, 0x58: 3, 0x59: 3, 0x5f: 3, 0x60: 6, 0x61: 5,
    0x62: 5, 0x63: 3, 0x72: 3, 0x73: 3, 0x75: 5, 0x76: 3, 0x7d: 3, 0x80: 5,
    0x82: 3, 0x85: 3, 0x86: 3, 0x87: 3, 0x89: 3, 0x8c: 3, 0x8d: 3, 0x8e: 3,
    0x90: 3, 0x92: 3,
})
# address operands (offsets in the command)
ADDR = {0xbf: [1], 0xfa: [1], 0xf8: [1, 3], 0xf0: [1, 3, 5, 7, 9], 0xf3: [1, 3, 5, 7, 9],
        0xeb: [1, 3, 5, 7, 9, 11, 13, 15]}   # $eb: jump by thread index
END_OPS = (0xff, 0xc0)          # end of script / return

# the espers: Advance animation entry (attack id + 150) -> scripts, init type
ESPERS = {
    # scripts: id -> layer (bg1 $a0 tiles, sprite $80, bg3 $80); "picture": the
    # init routine loads the esper's picture over that layer's graphics
    # "drop": sound commands left out (GBA script address -> its bytes). Advance
    # mixes sounds; the SNES driver starts a new one over the last. Leviathan's
    # bg3 script replays the entry sound ($80/$8c 00) 1.2 s into the wave ($3f,
    # started by the bg1 script), which cut the wave short.
    "leviathan": dict(entry=433, scripts={0x28A: "bg1", 0x28B: "sprite", 0x28C: "bg3"},
                      picture=0x28A, bg3_art=0x6FA886, bg3_pal=0x6FB886,
                      drop={0x351B: bytes([0x80, 0x8C, 0x00])}),
    # Cactuar's 1000 Needles: the picture is the vanilla Cactrot sprite (init type)
    "cactuar": dict(entry=434, scripts={0x28D: "bg1", 0x28E: "sprite"}, picture=0x28D),
    # 10,000 Needles: the big Cactuar (picture 417), needle art as sprite tiles $80+
    "cactuar_big": dict(entry=440, scripts={0x28F: "bg1", 0x290: "sprite"}, picture=0x28F,
                        obj_art=0x6F9866, obj_pal=0x6FA866),
    # Diabolos: the portal is the vanilla circle window; his art goes to the sprite
    # tiles (init) and later over the bg3 tiles ($80/$94: the sphere, 9 shades,
    # fitted to the 3 colours of a 2bpp layer). His smallest orb sits on the art
    # tiles of bg1's blank tile: moved to the blank cell 7 (sprite frames patched)
    "diabolos": dict(entry=435, scripts={0x292: "bg1", 0x293: "bg3", 0x294: "sprite"},
                     picture=0x292, obj_art=0x6FC8C6, obj_pal=0x6FD8C6,
                     obj_move={0x1F: 0x07},
                     bg3_art=0x6FC8C6, bg3_pal=0x6FD8C6, bg3_fit_frames=[2972]),
    # Gilgamesh: four attacks (entries 436-439) on two bg1 scripts; the swords as
    # sprite tiles; $299 (439) changes the picture to the companion ($80/$93)
    "gilgamesh": dict(entries=[436, 437, 438, 439],
                      scripts={0x295: "bg1", 0x296: "sprite", 0x297: "sprite", 0x298: "sprite",
                               0x299: "bg1", 0x29A: "sprite"},
                      picture=[0x295, 0x299], obj_art=0x6FB8A6, obj_pal=0x6FC8A6),
}
# the three Advance spells (magic $36-$38): Advance rewrote entries 54-56 for
# them (vanilla 54-56 are the Ramuh/Ifrit/Shiva summons the port keeps); they
# go after the espers as the port's animations 414-416 (ex/genju_btl.asm)
SPELLS = {
    # Flood's rain ($2a0) is a 3bpp tileset on bg3: Advance switches its bg3 to 256
    # colours for it, the SNES bg3 is 2bpp. Its colours: 0 clear, 1 white, 2-7 navy
    # (the blue wash); $a4 13 12 cycles 1-3 (the white falls through 1, 2, 3). In 4
    # colours: navy fixed in 1, the white alternating in 2-3 ($a4 22 12), tiles
    # converted (bg3_3bpp: value -> 2bpp colour, palette = these $6e colours); the
    # init ($5c + the tiles) is ex/genju_anim_ex.asm AnimTypeFlood (type $7f)
    "flood": dict(entry=54, scripts={0x29E: "sprite", 0x29F: "bg1", 0x2A0: "bg3"}, init_ex=True,
                  bg3_3bpp=dict(script=0x2A0, map=[0, 2, 3, 2, 1, 1, 1, 1], pal=[0, 7, 1, 2]),
                  patch={a: (bytes([0xA4, 0x13, 0x12]), bytes([0xA4, 0x22, 0x12]))
                         for a in (0x412A, 0x4131, 0x413A)}),
    # its sprite script ($829b) runs as the single extra thread, not per target (the
    # ball); Advance's init type $2d (vanilla: colour math only) also pauses bg1 and
    # bg3 until the ball arrives ($c2 c0): AnimTypeGravija (type $7f)
    "gravija": dict(entry=55, scripts={0x29B: "sprite", 0x29C: "bg1", 0x29D: "bg3"}, init_ex=True),
    "valor": dict(entry=56, scripts={0x2A1: "sprite", 0x2A2: "bg1"}),
}
FIRST_SPELL_ANIM = 414
FIRST_SCRIPT_EX = 0x28A         # the SNES table has ids up to $293 (650-659 unused)
SNES_SCRIPT_COUNT = 0x294
FIRST_ENTRY_EX = 433            # Advance's entry 433 = the port's animation 406


def u16(b, o):
    return struct.unpack_from("<H", b, o)[0]


def gptr(i):
    return u16(G, G_SCRIPT_PTRS + i * 2)


# ---------------------------------------------------------------- scripts
class Script:
    def __init__(self):
        self.code = {}          # gba address -> (bytes, [(operand offset, target)])
        self.labels = set()
        self.rel = []           # relative branches: (address, target)

    def walk(self, start, todo, header=False):
        a = start
        if header:                  # anim_script header: 2 bytes
            if a in self.code:
                return
            self.code[a] = (bytes(G[G_SCRIPT_BASE + a:G_SCRIPT_BASE + a + 2]), [])
            a += 2
        while True:
            if a in self.code:
                return
            b = G[G_SCRIPT_BASE + a:]
            op = b[0]
            refs = []
            if op < 0x80:
                n = 1
            elif op == 0x80:
                sub = b[1]
                if sub == 0x2D:     # jump by battle type: 3 addresses
                    refs = [(2, u16(b, 2)), (4, u16(b, 4)), (6, u16(b, 6))]
                    n = 8
                elif sub == 0x9B:   # Advance: jump by battle type & 3, 4 addresses
                    refs = [(2 + 2 * k, u16(b, 2 + 2 * k)) for k in range(4)]
                    n = 10
                elif sub == 0x32:   # jump table: words until the lowest target
                    k, lo = 0, 0x10000
                    while True:
                        t = u16(b, 2 + 2 * k)
                        lo = min(lo, t)
                        refs.append((2 + 2 * k, t))
                        k += 1
                        if a + 2 + 2 * k >= lo:
                            break
                    n = 2 + 2 * k
                else:
                    n = LEN_80.get(sub)
                    if n is None:
                        raise SystemExit(f"unknown command 80 {sub:02x} at {a:04x}")
            elif op == 0xc5:        # Advance: count n, then n+1 addresses
                cnt = b[1]
                refs = [(2 + 2 * k, u16(b, 2 + 2 * k)) for k in range(cnt + 1)]
                n = 2 + 2 * (cnt + 1)
            else:
                n = LEN_MAIN[op]
                if n is None:
                    raise SystemExit(f"unhandled command {op:02x} at {a:04x}")
                refs = [(p, u16(b, p)) for p in ADDR.get(op, [])]
            self.code[a] = (bytes(b[:n]), refs)
            for _, t in refs:
                self.labels.add(t)
                todo.append(t)
            # relative branches (forward, by the last operand byte): target =
            # address + length + offset; walk it too
            if op == 0xdb or (op == 0x80 and b[1] in (0x72, 0x74, 0x7D)):
                t = a + n + b[n - 1]
                self.rel.append((a, t))
                todo.append(t)
            if op in END_OPS or op == 0xfa:
                return
            a += n

    def emit(self, script_ids, drop=None, last_id=0, patch=None):
        """script_ids: the ported scripts; every id from FIRST_SCRIPT_EX to the
        last one gets a label (unused ones the empty GbaAnimNone)."""
        starts = {gptr(i): i for i in script_ids}
        last = max(max(script_ids), SNES_SCRIPT_COUNT - 1, last_id)
        name = {}
        for i in range(FIRST_SCRIPT_EX, last + 1):
            name[i] = f"GbaAnim_{gptr(i):04x}" if i in script_ids else "GbaAnimNone"
        out = []
        drop = dict(drop or {})
        dropped = set(drop)
        for a in sorted(self.code):
            if a in starts:
                i = starts[a]
                if i < SNES_SCRIPT_COUNT:
                    out.append(f"        array_label ATTACK_ANIM_SCRIPT, ATTACK_ANIM_SCRIPT::ATTACK_ANIM_SCRIPT_{i - 0x28A + 650}")
                out.append(f"; script ${i:03x}")
            if a in self.labels or a in starts:
                out.append(f"GbaAnim_{a:04x}:")
            data, refs = self.code[a]
            if a in drop:
                assert data == drop.pop(a), f"drop ${a:04x}: found {data.hex()}"
                out.append(f"        ; (Advance's ${a:04x}: " + " ".join(f"{x:02x}" for x in data) + " left out)")
                continue
            if patch and a in patch:    # same length, other bytes
                old, new = patch.pop(a)
                assert data == old and len(new) == len(old), f"patch ${a:04x}: found {data.hex()}"
                out.append(f"        .byte   " + ",".join(f"${x:02x}" for x in new)
                           + f"   ; (Advance's: " + " ".join(f"{x:02x}" for x in old) + ")")
                continue
            if data[0] == 0x8d:     # Advance's $8d (the SNES $8d = $8f): vector from
                # the attacker to the point (b1, b2): $80/$ae in ex/genju_anim_ex.asm
                out.append(f"        .byte   $80,$ae,${data[1]:02x},${data[2]:02x}")
                continue
            if data[0] == 0xc5:     # Advance's $c5 has a count and clamps the index;
                # the SNES $c5 has neither: $80/$af in ex/genju_anim_ex.asm
                out.append(f"        .byte   $80,$af,${data[1]:02x}")
                out.append("        .addr   " + ", ".join(f"GbaAnim_{t:04x}" for _, t in refs))
                continue
            pos = 0
            parts = []
            for off, t in sorted(refs):
                if off > pos:
                    parts.append(".byte   " + ",".join(f"${x:02x}" for x in data[pos:off]))
                parts.append(f".addr   GbaAnim_{t:04x}")
                pos = off + 2
            if pos < len(data):
                parts.append(".byte   " + ",".join(f"${x:02x}" for x in data[pos:]))
            out += ["        " + p for p in parts]
        assert not drop, f"drop: not found {[hex(k) for k in drop]}"
        assert not patch, f"patch: not found {[hex(k) for k in patch]}"
        # a relative branch only stays right if nothing between it and its target
        # changes size ($c5 and $8d become one byte longer, dropped commands vanish)
        for a, t in self.rel:
            for c in self.code:
                if a < c < t and (self.code[c][0][0] in (0xc5, 0x8d) or c in dropped):
                    raise SystemExit(f"relative branch at ${a:04x} spans a resized command at ${c:04x}")
        out.append("; ids not ported (yet)")
        for i in range(FIRST_SCRIPT_EX, SNES_SCRIPT_COUNT):
            if i not in script_ids:
                out.append(f"        array_label ATTACK_ANIM_SCRIPT, ATTACK_ANIM_SCRIPT::ATTACK_ANIM_SCRIPT_{i - 0x28A + 650}")
        out += ["GbaAnimNone:", "        .byte   $00,$20,$ff"]
        extra = [name[i] for i in range(SNES_SCRIPT_COUNT, last + 1)]
        return out, extra


def build_scripts(script_ids):
    s = Script()
    todo = []
    for i in script_ids:
        s.walk(gptr(i), todo, header=True)
    while todo:
        s.walk(todo.pop(), todo)
    missing = [t for t in s.labels if t not in s.code]
    assert not missing, missing
    return s


# ---------------------------------------------------------------- tiles
def gba_tile_px(k):
    t = G[G_TILES + k * 32:G_TILES + k * 32 + 32]
    return tuple((t[i // 2] >> (4 * (i & 1))) & 15 for i in range(64))


def snes_tile_px(k):
    t = V[V_TILES_3BPP + k * 24:V_TILES_3BPP + k * 24 + 24]
    return tuple(((t[y * 2] >> (7 - x)) & 1) | (((t[y * 2 + 1] >> (7 - x)) & 1) << 1)
                 | (((t[16 + y] >> (7 - x)) & 1) << 2) for y in range(8) for x in range(8))


def lum5(c):
    return (c & 31) * 3 + ((c >> 5) & 31) * 6 + ((c >> 10) & 31)


def nearest_map(pal):
    """colours 4-15 -> the closest of 1-3 (by brightness); 0-3 stay."""
    cols = struct.unpack("<16H", pal)
    near = {c: c for c in range(4)}
    for c in range(4, 16):
        near[c] = min((1, 2, 3), key=lambda k: abs(lum5(cols[k]) - lum5(cols[c])))
    return near, pal


def fitted_map(pal, art, cells):
    """3 colours fitted to the pixels of the given 16x16 cells (brightness
    k-means, weighted by use): returns (index -> 0..3, palette with them as
    colours 1-3, the rest kept)."""
    cols = struct.unpack("<16H", pal)
    count = [0] * 16
    for k in cells:
        base = 2 * (k & 7) + 32 * (k >> 3)
        for t in (base, base + 1, base + 16, base + 17):
            for b in art[t * 32:t * 32 + 32]:
                count[b & 15] += 1
                count[b >> 4] += 1
    used = sorted((c for c in range(1, 16) if count[c]), key=lambda c: lum5(cols[c]))
    centres = [lum5(cols[used[int(i * (len(used) - 1) / 2)]]) for i in range(3)]
    for _ in range(20):
        groups = [[], [], []]
        for c in used:
            groups[min(range(3), key=lambda g: abs(centres[g] - lum5(cols[c])))].append(c)
        centres = [sum(lum5(cols[c]) * count[c] for c in g) / max(1, sum(count[c] for c in g))
                   if g else centres[i] for i, g in enumerate(groups)]
    new = list(cols)
    for i, g in enumerate(groups):
        w = sum(count[c] for c in g) or 1
        rgb = [round(sum(((cols[c] >> (5 * ch)) & 31) * count[c] for c in g) / w) for ch in range(3)]
        new[1 + i] = rgb[0] | rgb[1] << 5 | rgb[2] << 10
    near = {0: 0}
    for c in range(1, 16):
        near[c] = 1 + min(range(3), key=lambda g: abs(centres[g] - lum5(cols[c])))
    return near, struct.pack("<16H", *new)


def linear_to_snes2(data, near):
    """GBA 4bpp tiles -> SNES 2bpp, colours mapped by near (index -> 0..3)."""
    out = bytearray()
    for i in range(0, len(data), 32):
        t = data[i:i + 32]
        o = bytearray(16)
        for y in range(8):
            for x in range(8):
                c = near[(t[y * 4 + x // 2] >> (4 * (x & 1))) & 15]
                b = 7 - x
                o[y * 2] |= (c & 1) << b
                o[y * 2 + 1] |= ((c >> 1) & 1) << b
        out += o
    return bytes(out)


def linear_to_snes4(data):
    out = bytearray()
    for i in range(0, len(data), 32):
        t = data[i:i + 32]
        o = bytearray(32)
        for y in range(8):
            for x in range(8):
                c = (t[y * 4 + x // 2] >> (4 * (x & 1))) & 15
                b = 7 - x
                o[y * 2] |= (c & 1) << b
                o[y * 2 + 1] |= ((c >> 1) & 1) << b
                o[16 + y * 2] |= ((c >> 2) & 1) << b
                o[16 + y * 2 + 1] |= ((c >> 3) & 1) << b
        out += o
    return bytes(out)


def check_tables():
    """Fail unless the GBA tables are where this tool reads them (compared with
    the vanilla SNES data Advance kept)."""
    v_ptrs = [u16(V, V_SCRIPT_PTRS + i * 2) for i in range(648)]
    same = sum(V[V_SCRIPTS + v_ptrs[i]:][:10] == G[G_SCRIPT_BASE + gptr(i):][:10] for i in range(648))
    if same < 300:
        raise SystemExit(f"script pointer table: only {same} of 648 vanilla scripts match")
    same = sum(G[G_GFX_PROP + i * 6:][:6] == V[V_GFX_PROP + i * 6:][:6] for i in range(650))
    if same != 650:
        raise SystemExit(f"frame records: {same} of 650 match vanilla")
    snes_tiles = {}
    for k in range(V_TILES_3BPP_COUNT):
        snes_tiles.setdefault(snes_tile_px(k), k)
    for t in range(0, 384, 7):
        gw = struct.unpack_from("<32H", G, G_TILESETS_3BPP + t * 64)
        vw = struct.unpack_from("<32H", V, V_TILESETS_3BPP + t * 64)
        if any(gba_tile_px(g & 0x3FFF) != snes_tile_px(v & 0x3FFF) for g, v in zip(gw, vw)):
            raise SystemExit(f"tile store or 3bpp tileset {t}: GBA tiles differ from vanilla")
    # Advance changed 22 of the 406 vanilla entries (the three spells' 54-56 and 19
    # others: bg1 script $3b dropped, init types, two sounds; not ported here)
    same = sum(G[G_ANIM_PROP + i * 15:][:14] == V[V_ANIM_PROP + i * 14:][:14] for i in range(406))
    if same != 384:
        raise SystemExit(f"animation entries: {same} of 406 match vanilla (expected 384)")
    # the spells' init types: Advance kept $5c and $10 and changed $2d (it pauses bg1
    # and bg3; Merton, its vanilla user, moved to the identical $23)
    if G[G_ANIM_PROP + 23 * 15 + 10] != 0x23 or [G[G_ANIM_PROP + e * 15 + 10] for e in (54, 55, 56)] != [0x5C, 0x2D, 0x10]:
        raise SystemExit("animation entries 23, 54-56: init types are not the expected ones")
    start, ptrs = struct.unpack_from("<II", G, G_FRAMES_EX + 0xE000)
    if (start, ptrs) != (G_FRAMES_EX_DATA - G_FRAMES_EX, G_FRAMES_EX_PTRS - G_FRAMES_EX):
        raise SystemExit("new frame layouts: header does not match")
    return snes_tiles


def check_tileset(rec, layer, snes_tiles):
    """The port loads vanilla tilesets: Advance's must show the same tiles."""
    tset = rec[1] | ((rec[0] & 0x40) << 2)
    if rec[0] & 0x80:               # 2bpp
        if G[G_TILESETS_2BPP + tset * 64:][:64] != V[V_TILESETS_2BPP + tset * 64:][:64]:
            return f"2bpp tileset {tset}"
        return None
    n = 0xA0 if layer == "bg1" else 0x80
    gw = struct.unpack_from(f"<{n}H", G, G_TILESETS_3BPP + tset * 64)
    vw = struct.unpack_from(f"<{n}H", V, V_TILESETS_3BPP + tset * 64)
    for g, v in zip(gw, vw):
        if snes_tiles.get(gba_tile_px(g & 0x3FFF)) != snes_tiles.get(snes_tile_px(v & 0x3FFF)) \
                or (g & 0xC000) != (v & 0xC000):
            return f"3bpp tileset {tset}"
    return None


def main():
    os.makedirs(OUT, exist_ok=True)
    snes_tiles = check_tables()
    layer, used, drop, picture, obj_moves = {}, [], {}, set(), []
    for name, e in ESPERS.items():
        layer.update(e["scripts"])
        used += sorted(e["scripts"])
        drop.update(e.get("drop", {}))
        if "picture" in e:
            picture.update(e["picture"] if isinstance(e["picture"], list) else [e["picture"]])
        # init routine: sprite tiles $80-$ff (vram $2800) and palette 11. Sprite
        # tile $ee-$ef/$fe-$ff is the blank bg1 tile $2ee: those must stay blank
        if "obj_art" in e:
            art = bytearray(G[e["obj_art"]:e["obj_art"] + 0x1000])
            cell_tiles = lambda k: [2 * (k & 7) + 32 * (k >> 3) + d for d in (0, 1, 16, 17)]
            for src, dst in e.get("obj_move", {}).items():
                for ts, td in zip(cell_tiles(src), cell_tiles(dst)):
                    assert not any(art[td * 32:td * 32 + 32]), f"{name}: cell ${dst:02x} is not blank"
                    art[td * 32:td * 32 + 32] = art[ts * 32:ts * 32 + 32]
                    art[ts * 32:ts * 32 + 32] = bytes(32)
                sprite_ids = [i for i, l in e["scripts"].items() if l == "sprite"]
                obj_moves.append((sprite_ids, src, dst))
            for t in (0x6E, 0x6F, 0x7E, 0x7F):
                if any(art[t * 32:t * 32 + 32]):
                    raise SystemExit(f"{name}: art tile ${t:02x} is not blank (it is bg1's blank tile)")
            open(f"{OUT}/obj_{name}.4bpp", "wb").write(linear_to_snes4(art))
            open(f"{OUT}/obj_{name}.pal", "wb").write(G[e["obj_pal"]:e["obj_pal"] + 32])
        # init routine: bg3 animation tiles and their palette
        if "bg3_art" in e:
            pal = G[e["bg3_pal"]:e["bg3_pal"] + 32]
            art = G[e["bg3_art"]:e["bg3_art"] + 0x1000]
            if "bg3_fit_frames" in e:
                cells = set()
                for f in e["bg3_fit_frames"]:
                    a = G_FRAMES_EX + u16(G, G_FRAMES_EX_PTRS + (f - FIRST_FRAME_EX) * 2)
                    while G[a:a + 2] != b"\xff\xff":
                        cells.add(G[a + 1] & 0x3F)
                        a += 2
                near, pal = fitted_map(pal, art, sorted(cells))
            else:
                near, pal = nearest_map(pal)
            open(f"{OUT}/bg3_{name}.2bpp", "wb").write(linear_to_snes2(art, near))
            open(f"{OUT}/bg3_{name}.pal", "wb").write(pal)
    patch = {}
    for name, e in SPELLS.items():
        layer.update(e["scripts"])
        used += sorted(e["scripts"])
        patch.update(e.get("patch", {}))
        if "bg3_3bpp" in e:         # a 3bpp tileset on bg3 -> 2 KB of 2bpp tiles
            b = e["bg3_3bpp"]       # (the 128 tiles LoadBG3AnimGfx would load)
            rec = G[G_GFX_PROP + b["script"] * 6:G_GFX_PROP + b["script"] * 6 + 6]
            assert not rec[0] & 0x80, f"{name}: bg3 tileset is already 2bpp"
            tset = rec[1] | ((rec[0] & 0x40) << 2)
            ws = struct.unpack_from("<128H", V, V_TILESETS_3BPP + tset * 64)
            gw = struct.unpack_from("<128H", G, G_TILESETS_3BPP + tset * 64)
            out2 = bytearray()
            for w, g in zip(ws, gw):
                assert snes_tiles.get(gba_tile_px(g & 0x3FFF)) == snes_tiles.get(snes_tile_px(w & 0x3FFF))
                px = snes_tile_px(w & 0x3FFF)
                for y in range(8):
                    sy = 7 - y if w & 0x8000 else y
                    row = [b["map"][px[sy * 8 + (7 - x if w & 0x4000 else x)]] for x in range(8)]
                    out2 += bytes([sum(((c & 1) << (7 - x)) for x, c in enumerate(row)),
                                   sum((((c >> 1) & 1) << (7 - x)) for x, c in enumerate(row))])
            # (2bpp tile = 8 rows of 2 bytes: plane 0, plane 1)
            pals = struct.unpack_from("<8H", V, V_PALETTES + G[G_ANIM_PROP + e["entry"] * 15 + 8] * 16)
            open(f"{OUT}/bg3_{name}.2bpp", "wb").write(bytes(out2))
            open(f"{OUT}/bg3_{name}.pal", "wb").write(struct.pack("<4H", *[pals[k] for k in b["pal"]]))
    # the entries go from 433 to the last ported one; the ones in between that
    # are not ported yet still get script ids (an empty script) and records
    entries_of = lambda e: e.get("entries", [e.get("entry")])
    last_entry = max(max(entries_of(e)) for e in ESPERS.values())
    last_id = max(used)
    for k in range(FIRST_ENTRY_EX, last_entry + 1):
        for w in struct.unpack_from("<3H", G, G_ANIM_PROP + k * 15):
            if w != 0xFFFF:
                last_id = max(last_id, w & 0x7FFF)
    sc = build_scripts(sorted(used))
    inc, extra_ptrs = sc.emit(set(used), drop, last_id, patch)
    # frame records for every id from FIRST_SCRIPT_EX on (Advance's own records)
    gfx_prop, last_frame = bytearray(), FIRST_FRAME_EX
    for i in range(FIRST_SCRIPT_EX, last_id + 1):
        rec = G[G_GFX_PROP + i * 6:G_GFX_PROP + i * 6 + 6]
        if i in layer:
            if i not in picture:
                bad = check_tileset(rec, layer[i], snes_tiles)
                if bad:
                    raise SystemExit(f"script ${i:03x}: Advance's {bad} differs from vanilla "
                                     "(new tiles or tilesets are not supported)")
            fo = rec[2] | rec[3] << 8
            last_frame = max(last_frame, fo + (rec[0] & 0x3F) - 1)
        gfx_prop += rec
    # animation entries 433..last ported one, as the port's 406+ (init types
    # $80-$85 become $7f: ex/genju_anim_ex.asm picks the esper by its bg1 script)
    props = []
    for k in range(FIRST_ENTRY_EX, last_entry + 1):
        r = bytearray(G[G_ANIM_PROP + k * 15:G_ANIM_PROP + k * 15 + 14])
        if r[10] >= 0x80:
            r[10] = 0x7F
        who = [n for n, e in ESPERS.items() if k in entries_of(e)]
        props.append(f"        .byte   " + ",".join(f"${x:02x}" for x in r)
                     + f"   ; {k - FIRST_ENTRY_EX + 406}: Advance's {k}" + (f" ({who[0]})" if who else " (not ported)"))
    assert 406 + len(props) == FIRST_SPELL_ANIM, "the spells' animation numbers moved"
    for k, (name, e) in enumerate(SPELLS.items()):
        r = G[G_ANIM_PROP + e["entry"] * 15:G_ANIM_PROP + e["entry"] * 15 + 14]
        r = bytearray(r)
        assert r[10] < 0x80, f"{name}: Advance-only init type"
        if e.get("init_ex"):        # the vanilla type plus the port's own work:
            r[10] = 0x7F            # ex/genju_anim_ex.asm picks it by bg1 script
        props.append(f"        .byte   " + ",".join(f"${x:02x}" for x in r)
                     + f"   ; {FIRST_SPELL_ANIM + k}: Advance's {e['entry']} ({name})")
    open(f"{OUT}/anim_prop.inc", "w").write(
        "; generated by tools/gba_summon_anim.py: animations 406+ (Advance's 433+)\n" + "\n".join(props) + "\n")
    open(f"{OUT}/script_ptrs.inc", "w").write(
        "; generated by tools/gba_summon_anim.py: script ids $294+\n"
        + "".join(f"        .addr   .loword({n})\n" for n in extra_ptrs))
    # Advance's new frame layouts 2948..last_frame as one block: its pointers
    # repeat and go backwards, so keep the block whole (the loader stops at the
    # next pointer or FF FF, as on Advance)
    nf = last_frame - FIRST_FRAME_EX + 1
    gp = [u16(G, G_FRAMES_EX_PTRS + k * 2) for k in range(nf + 1)]
    base = G_FRAMES_EX_DATA - G_FRAMES_EX
    end = min([p for p in gp if p > max(gp[:nf])] + [G_FRAMES_EX_PTRS - G_FRAMES_EX])
    gp[nf] = end
    assert min(gp) == base and max(gp) == end, "frame pointers outside the block"
    frames = bytearray(G[G_FRAMES_EX + base:G_FRAMES_EX + end])
    # cells moved in the sprite art: patch the frames of those sprite scripts
    for ids, src, dst in obj_moves:
        mine = set()
        for i in ids:
            rec = G[G_GFX_PROP + i * 6:G_GFX_PROP + i * 6 + 6]
            fo = rec[2] | rec[3] << 8
            mine.update(range(fo, fo + (rec[0] & 0x3F)))
        for f in sorted(mine):
            if f < FIRST_FRAME_EX:
                continue
            a = gp[f - FIRST_FRAME_EX] - base
            start = a
            while frames[a:a + 2] != b"\xff\xff" and a < len(frames):
                if frames[a + 1] & 0x3F == src:
                    frames[a + 1] = (frames[a + 1] & 0xC0) | dst
                    others = [g for g in range(FIRST_FRAME_EX, last_frame + 1)
                              if g not in mine and start <= gp[g - FIRST_FRAME_EX] - base <= a]
                    assert not others, f"frame {f} is shared with {others}"
                a += 2
    open(f"{OUT}/scripts.inc", "w").write(
        "; generated by tools/gba_summon_anim.py from the user's GBA ROM (not in git)\n\n"
        + "\n".join(inc) + "\n")
    open(f"{OUT}/gfx_prop.bin", "wb").write(bytes(gfx_prop))
    open(f"{OUT}/frames.bin", "wb").write(frames)
    open(f"{OUT}/frames_ptrs.inc", "w").write(
        f"; generated by tools/gba_summon_anim.py: frame layouts 2948-{last_frame}, then the end\n"
        + "".join(f"        .addr   .loword(AttackAnimFramesEx + ${p - base:04x})\n" for p in gp))
    print(f"{OUT}: {len(ESPERS)} espers + {len(SPELLS)} spells, {len(props)} entries, {len(gfx_prop) // 6} frame records, "
          f"frames 2948-{last_frame} ({len(frames)} bytes); GBA tables checked")


if __name__ == "__main__":
    main()
