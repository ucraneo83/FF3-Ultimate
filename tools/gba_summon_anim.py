#!/usr/bin/env python3
"""FF6 Advance summon animations of the new espers, from the user's own GBA ROM.

Advance's battle animation engine is the SNES one (recompiled 65816), with its
data moved and some new commands. This copies the animation of an esper into
the SNES build:

  scripts.inc     its animation scripts and the shared routines they call,
                  relocated (address operands become labels); the scripts get
                  the ids Advance gives them ($28A+, unused on the SNES)
  gfx_prop.bin    frame records (6 bytes) of those script ids, appended to
                  AttackGfxProp; tilesets Advance rebuilt are replaced by the
                  port's own copies (tileset.bin)
  frames.bin      Advance's new frame layouts (2948+), appended to
                  AttackAnimFrames; frames_ptrs.inc their pointers
  tileset.bin     3bpp tilesets for layers whose Advance tileset differs from
                  the SNES one (SNES tile numbers, new tiles from $1500)
  tiles_3bpp.bin  tiles Advance added (SNES 3bpp), tile numbers $1500+
  bg3_<n>.2bpp    bg3 animation tiles loaded by the esper's init routine: Advance
                  loads 128 GBA 4bpp tiles over its bg3 animation tiles; the
                  SNES bg3 is 2bpp, so colours above 3 are mapped to the
                  nearest of colours 1-3 (the wave crest; the sea is exact)
  bg3_<n>.pal     its 16 colours (palette 1: bg3 palette 4 = colours 0-3)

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
G_FRAMES_EX = 0x670000          # new frame layouts 2948+: pointers at 0x67EED2
G_FRAMES_EX_PTRS = 0x67EED2
G_TILESETS_3BPP = 0x750000
G_TILES = 0x650858              # 4bpp linear copies of the 3bpp attack tiles (GBA numbering)

# SNES (vanilla) offsets
V_TILESETS_3BPP = 0x120000
V_TILES_3BPP = 0x130000
V_TILES_3BPP_COUNT = 0x1CA00 // 24

FIRST_FRAME_EX = 2948
NEW_TILE_FIRST = 0x1500         # D3/0000 + $1500 * 24 = D4/F800 (attack_gfx_3bpp_ex)
NEW_TILESET_FIRST = 384         # after the SNES tilesets (D2/6000)

# script command lengths ($80 sub-commands by second byte); others by table
LEN_MAIN = {
    0x80: None, 0x81: 3, 0x82: 3, 0x83: 2, 0x84: 2, 0x85: 1, 0x86: 2, 0x87: 2,
    0x88: 2, 0x89: 2, 0x8a: 1, 0x8b: 2, 0x8c: 1, 0x8e: 2, 0x8f: 2, 0x90: 2,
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
    0xea: 2, 0xeb: None, 0xec: 2, 0xed: 3, 0xee: 2, 0xef: 3, 0xf0: 11, 0xf1: 2,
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
ADDR = {0xbf: [1], 0xfa: [1], 0xf8: [1, 3], 0xf0: [1, 3, 5, 7, 9], 0xf3: [1, 3, 5, 7, 9]}
END_OPS = (0xff, 0xc0)          # end of script / return

# the espers: Advance animation entry (attack id + 150) -> scripts, init type
ESPERS = {
    # scripts: id -> layer (bg1 $a0 tiles, sprite $80, bg3 $80); "picture": the
    # init routine loads the esper's picture over that layer's graphics
    "leviathan": dict(entry=433, scripts={0x28A: "bg1", 0x28B: "sprite", 0x28C: "bg3"},
                      picture=0x28A, bg3_art=0x6FA886, bg3_pal=0x6FB886),
}


def u16(b, o):
    return struct.unpack_from("<H", b, o)[0]


def gptr(i):
    return u16(G, G_SCRIPT_PTRS + i * 2)


# ---------------------------------------------------------------- scripts
class Script:
    def __init__(self):
        self.code = {}          # gba address -> (bytes, [(operand offset, target)])
        self.labels = set()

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
                if sub == 0x32:     # jump table: words until the lowest target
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
            if op in END_OPS or op == 0xfa:
                return
            a += n

    def emit(self, script_ids):
        starts = {gptr(i): i for i in script_ids}
        out = []
        for a in sorted(self.code):
            if a in starts:
                i = starts[a]
                out.append(f"        array_label ATTACK_ANIM_SCRIPT, ATTACK_ANIM_SCRIPT::ATTACK_ANIM_SCRIPT_{i - 0x28A + 650}")
            if a in self.labels or a in starts:
                out.append(f"GbaAnim_{a:04x}:")
            data, refs = self.code[a]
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
        return out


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


def px_to_snes3(px):
    out = bytearray(24)
    for y in range(8):
        for x in range(8):
            c = px[y * 8 + x]
            assert c < 8, "a new tile with more than 8 colours"
            b = 7 - x
            out[y * 2] |= (c & 1) << b
            out[y * 2 + 1] |= ((c >> 1) & 1) << b
            out[16 + y] |= ((c >> 2) & 1) << b
    return bytes(out)


def linear_to_snes2(data, pal):
    """GBA 4bpp tiles -> SNES 2bpp; colours 4-15 -> the closest of 1-3."""
    rgb = [((c & 31), (c >> 5) & 31, (c >> 10) & 31) for c in struct.unpack("<16H", pal)]
    lum = [r * 3 + g * 6 + b for r, g, b in rgb]
    near = {c: c for c in range(4)}
    for c in range(4, 16):
        near[c] = min((1, 2, 3), key=lambda k: abs(lum[k] - lum[c]))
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


def main():
    os.makedirs(OUT, exist_ok=True)
    snes_tiles = {}
    for k in range(V_TILES_3BPP_COUNT):
        snes_tiles.setdefault(snes_tile_px(k), k)
    new_tiles, tilesets, inc, gfx_prop = [], [], [], bytearray()
    frames, frame_ptrs = b"", []
    for name, e in ESPERS.items():
        ids = sorted(e["scripts"])
        sc = build_scripts(ids)
        inc += [f"; {name}: scripts ${ids[0]:03x}-${ids[-1]:03x}"] + sc.emit(ids) + [""]
        for i in ids:
            rec = bytearray(G[G_GFX_PROP + i * 6:G_GFX_PROP + i * 6 + 6])
            bpp2 = rec[0] & 0x80
            tset = rec[1] | ((rec[0] & 0x40) << 2)
            if not bpp2 and i != e.get("picture"):
                # Advance rebuilt the 3bpp tilesets: same tiles, other lists. The
                # layer loads $a0 (bg1) or $80 (sprite) words from the set on
                n = 0xA0 if e["scripts"][i] == "bg1" else 0x80
                gw = struct.unpack_from(f"<{n}H", G, G_TILESETS_3BPP + tset * 64)
                vw = struct.unpack_from(f"<{n}H", V, V_TILESETS_3BPP + tset * 64)
                words = []
                for w in gw:
                    px = gba_tile_px(w & 0x3FFF)
                    if px in snes_tiles:
                        k = snes_tiles[px]
                    else:
                        if px not in new_tiles:
                            new_tiles.append(px)
                        k = NEW_TILE_FIRST + new_tiles.index(px)
                    words.append(k | (w & 0xC000))
                if tuple(words) != vw:
                    # a tileset of the port's own (sets 384+), padded to 64 bytes
                    nset = NEW_TILESET_FIRST + len(tilesets) // 32
                    tilesets += words + [0] * (-len(words) % 32)
                    rec[1] = nset & 0xFF
                    rec[0] = (rec[0] & ~0x40) | ((nset >> 2) & 0x40)
            gfx_prop += rec
        # new frame layouts used by these scripts
        used = set()
        for i in ids:
            rec = G[G_GFX_PROP + i * 6:G_GFX_PROP + i * 6 + 6]
            fo = rec[2] | rec[3] << 8
            for f in range(fo, fo + (rec[0] & 0x3F)):
                if f >= FIRST_FRAME_EX:
                    used.add(f)
        if used:
            last = max(used)
            assert min(used) == FIRST_FRAME_EX + len(frame_ptrs), "frames must follow on"
            gp = [u16(G, G_FRAMES_EX_PTRS + (f - FIRST_FRAME_EX) * 2) for f in range(min(used), last + 2)]
            base = gp[0]
            end = gp[-1]
            frames += G[G_FRAMES_EX + base:G_FRAMES_EX + end]
            frame_ptrs += [p - base for p in gp[1:]]
        # init routine: bg3 animation tiles and their palette
        if "bg3_art" in e:
            pal = G[e["bg3_pal"]:e["bg3_pal"] + 32]
            open(f"{OUT}/bg3_{name}.2bpp", "wb").write(linear_to_snes2(G[e["bg3_art"]:e["bg3_art"] + 0x1000], pal))
            open(f"{OUT}/bg3_{name}.pal", "wb").write(pal)
    open(f"{OUT}/scripts.inc", "w").write(
        "; generated by tools/gba_summon_anim.py from the user's GBA ROM (not in git)\n\n"
        + "\n".join(inc) + "\n")
    open(f"{OUT}/gfx_prop.bin", "wb").write(bytes(gfx_prop))
    open(f"{OUT}/frames.bin", "wb").write(frames)
    open(f"{OUT}/frames_ptrs.inc", "w").write(
        "; generated by tools/gba_summon_anim.py: frame layouts 2949+ (2948 =\n"
        "; AttackAnimFramesEx, the start of frames.bin, in btlgfx/gfx_cmd.asm)\n"
        + "".join(f"        .addr   .loword(AttackAnimFramesEx + ${p:04x})\n" for p in frame_ptrs))
    open(f"{OUT}/tileset.bin", "wb").write(b"".join(struct.pack("<H", w) for w in tilesets))
    open(f"{OUT}/tiles_3bpp.bin", "wb").write(b"".join(px_to_snes3(p) for p in new_tiles))
    print(f"{OUT}: {len(gfx_prop) // 6} frame records, {len(frame_ptrs)} new frames "
          f"({len(frames)} bytes), {len(tilesets) // 32} tilesets, {len(new_tiles)} new tiles")


if __name__ == "__main__":
    main()
