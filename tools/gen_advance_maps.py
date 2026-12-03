#!/usr/bin/env python3
"""Copy the data of FF6 Advance's new maps ($19f-$1af) from the user's own GBA
ROM into assets/data/field_ex/.

  map_prop_ex.bin       map properties of maps $19f-$1af (33 bytes each)
  map_prop_snes.bin     Advance's properties for SNES maps $0de-$0e6 (the
                        Soul Shrine, Leviathan, den entrance and Gilgamesh
                        maps, which are blank or unused on the SNES)
  long_entrance.bin/.ptr  the SNES long entrances plus those of the new maps
  sub_tilemap/NNN.lz    tilemaps 350-388 (SNES LZSS format, byte for byte)
  colosseum_prop_ex.bin colosseum entries of the new items $100-$10e

The SNES assets are only read, so the tool can be rerun at any time.  The output
is game data: it is not tracked by git.

Usage: python3 -I tools/gen_advance_maps.py <ff6 advance.gba>
"""
import os
import struct
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FIELD = os.path.join(ROOT, "assets", "data", "field")
OUT = os.path.join(ROOT, "assets", "data", "field_ex")

SNES_MAPS, MAPS = 0x19F, 0x1B0       # first new map, map count with the new ones
MAP_PROP_SIZE = 33
GBA_MAP_PROP = 0x6E1880
GBA_LONG_PTRS = 0x5FD5D2             # 513 words, then the data (SNES layout)
LONG_SIZE = 7
GBA_TILEMAP_PTRS = 0x7FF3FC          # 3-byte offsets from the GBA tilemap base
GBA_TILEMAP_BASE = 0x548446
SNES_TILEMAPS, TILEMAPS = 350, 389
SNES_PROP_FIRST, SNES_PROP_END = 0x0DE, 0x0E7   # SNES maps Advance fills in
GBA_COLOSSEUM = 0x62A618             # 271 entries of 4 bytes (SNES: 256)
COLOSSEUM_EX = 15


def read_ptr(path):
    head, ptrs = {}, {}
    for line in open(path):
        k, v = (x.strip() for x in line.split("="))
        if k.startswith("_"):
            ptrs[int(k[1:])] = int(v)
        else:
            head[k] = int(v)
    return [ptrs[i] for i in range(head["COUNT"])], head["SIZE"]


def write(name, data):
    path = os.path.join(OUT, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def map_prop(g):
    data = g[GBA_MAP_PROP + SNES_MAPS * MAP_PROP_SIZE:GBA_MAP_PROP + MAPS * MAP_PROP_SIZE]
    # the GBA table holds the SNES maps in front of the new ones
    snes = open(os.path.join(FIELD, "map_prop.bin"), "rb").read()
    same = sum(g[GBA_MAP_PROP + i] == snes[i] for i in range(len(snes)))
    assert same > len(snes) * 0.95, "map_prop not found in the GBA ROM"
    write("map_prop_ex.bin", data)
    write("map_prop_snes.bin", g[GBA_MAP_PROP + SNES_PROP_FIRST * MAP_PROP_SIZE:
                                 GBA_MAP_PROP + SNES_PROP_END * MAP_PROP_SIZE])
    return len(data) // MAP_PROP_SIZE


def long_entrance(g):
    ptrs, size = read_ptr(os.path.join(FIELD, "long_entrance.ptr"))
    snes = open(os.path.join(FIELD, "long_entrance.bin"), "rb").read()
    assert len(ptrs) == 512 and len(snes) == size
    words = struct.unpack("<513H", g[GBA_LONG_PTRS:GBA_LONG_PTRS + 0x402])
    assert words[0] == 0x402 and all(a <= b for a, b in zip(words, words[1:]))
    out, new_ptrs, added = bytearray(), [], 0
    for i in range(512):
        new_ptrs.append(len(out))
        e = snes[ptrs[i]:ptrs[i + 1] if i < 511 else size]
        # new maps, and the SNES maps $0de-$0e6 that are empty on the SNES
        # (Soul Shrine island $0e5 <-> shrine $0e6)
        if SNES_MAPS <= i < MAPS or (SNES_PROP_FIRST <= i < SNES_PROP_END and not e):
            e = g[GBA_LONG_PTRS + words[i]:GBA_LONG_PTRS + words[i + 1]]
            assert len(e) % LONG_SIZE == 0
            added += len(e) // LONG_SIZE
        out += e
    write("long_entrance.bin", bytes(out))
    text = [f"SIZE = {len(out)}", "COUNT = 512", "ITEM_SIZE = 0"]
    text += [f"_{i} = {p}" for i, p in enumerate(new_ptrs)]
    write("long_entrance.ptr", ("\n".join(text) + "\n").encode())
    return added


def tilemaps(g):
    def ptr(i):
        o = GBA_TILEMAP_PTRS + 3 * i
        return int.from_bytes(g[o:o + 3], "little")
    for i in range(SNES_TILEMAPS, TILEMAPS):
        blob = g[GBA_TILEMAP_BASE + ptr(i):GBA_TILEMAP_BASE + ptr(i + 1)]
        # the first word of a compressed block is its size
        assert len(blob) == struct.unpack("<H", blob[:2])[0], f"tilemap {i}"
        write(f"sub_tilemap/{i}.lz", blob)
    return TILEMAPS - SNES_TILEMAPS


GBA_TRIGGERS = (0x303AC, 0x30DEC)    # u16 map, x, y, u24 event, 0
GBA_NPCS = (0x30DEE, 0x3122E)        # 9-byte SNES npc, u16 map


def records(g, span, size, map_at):
    out = {}
    for o in range(span[0], span[1] - size + 1, size):
        r = g[o:o + size]
        out.setdefault(r[map_at] | r[map_at + 1] << 8, []).append(r)
    return out


def triggers(g):
    """Positions only: every trigger runs EventReturn until the events are ported."""
    recs, text, n = records(g, GBA_TRIGGERS, 8, 0), [], 0
    for m in range(SNES_MAPS, MAPS):
        if m > SNES_MAPS:                # the $19f label is in event_trigger.asm
            text.append(f"        array_label EVENT_TRIGGER, {m}")
        for r in recs.get(m, []):
            text.append(f"        event_trigger {{{r[2]}, {r[3]}}}, EventReturn")
            n += 1
    write("event_trigger.inc", ("\n".join(text) + "\n").encode())
    return n


def npcs(g):
    """The SNES npc records with a stub event; npcs with byte 4 bit 7 set have no
    event (bytes 0-2 are graphics data) and are copied unchanged."""
    recs, text, n = records(g, GBA_NPCS, 11, 9), [], 0
    for m in range(SNES_MAPS, MAPS):
        if m > SNES_MAPS:
            text.append(f"        array_label NPC_PROP, {m}")
        for r in recs.get(m, []):
            b = ", ".join(f"${v:02x}" for v in r[3:9])
            if r[4] & 0x80:
                text.append("        .byte " + ", ".join(f"${v:02x}" for v in r[:9]))
            else:
                text.append(f"        .faraddr (EventReturn - EventScript) | ${r[2] & 0xFC:02x}0000")
                text.append("        .byte " + b)
            n += 1
    write("npc_prop.inc", ("\n".join(text) + "\n").encode())
    return n


def colosseum(g):
    t = g[GBA_COLOSSEUM:GBA_COLOSSEUM + (256 + COLOSSEUM_EX) * 4]
    # the SNES entries: byte 1 is always $40, byte 3 is 0 or $ff
    assert all(t[i * 4 + 1] == 0x40 and t[i * 4 + 3] in (0, 0xFF) for i in range(256)),         "colosseum table not found in the GBA ROM"
    ex = t[256 * 4:]
    write("colosseum_prop_ex.bin", ex)
    return len(ex) // 4


def main():
    g = open(sys.argv[1], "rb").read()
    print(f"{map_prop(g)} map properties")
    print(f"{long_entrance(g)} long entrances")
    print(f"{tilemaps(g)} tilemaps")
    print(f"{colosseum(g)} colosseum entries")
    # triggers, npcs and startup events with their events (P3)
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import gen_advance_events
    gen_advance_events.generate(sys.argv[1])


if __name__ == "__main__":
    main()
