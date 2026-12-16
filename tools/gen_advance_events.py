#!/usr/bin/env python3
"""Generate the event code of the FF6 Advance maps $19f-$1ae (and of Advance's
new-content entries on some SNES maps) and the event pointers of their
triggers, npcs and startup events, as asm includes in
assets/data/field_ex (from the user's GBA ROM: not tracked by git).

  event_ex.asm         Advance's event code reachable from those maps, in the
                       event_cmd.mac syntax (assembled into EventScriptEx)
  event_trigger.inc    triggers of maps $19f-$1af
  npc_prop.inc         npcs of maps $19f-$1af
  map_init_event.inc   startup events of maps $19f-$1ae
  snes_trigger_XXX.inc, snes_npc_XXX.inc
                       triggers and npcs Advance adds to the SNES maps in
                       SNES_EX_MAPS (their startup events: MapInitEx_XXX)

Usage: python3 -I tools/gen_advance_events.py [ff6 advance.gba]
Needs the vanilla SNES build in ~/ff6-main (the disassembler aligns the GBA
script with it) and this repo's last build's .dbg (enum names).
"""
import io
import os
MAIN = os.environ.get("FF6_MAIN", os.path.expanduser("~/ff6-main"))   # vanilla (main branch) build, see tools/build_gba.sh
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gba_event_dis as gd  # noqa: E402

OUT = os.path.join(HERE, "..", "assets", "data", "field_ex")
SNES_MAPS, MAPS = 0x19F, 0x1B0          # new maps; $1af is an empty list
EVENT_MAPS = range(0x19F, 0x1AF)
# SNES maps whose Advance entries add new content (rumors, Excalipoor
# auction, esper scenes, Dragons' Den entrance and reset); the other SNES-map
# entries are Advance's rewrites of vanilla events and are not ported.
SNES_EX_MAPS = (0x00B, 0x04A, 0x074, 0x0A9, 0x0C6, 0x0C7, 0x0C8, 0x0DE, 0x0DF, 0x0E3, 0x0E4, 0x0E5, 0x0E6,
                0x11C, 0x19D)


def write(name, text):
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, name), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


GBA_FORMATION_PROP = 0x61B928         # 4 bytes x 645
GBA_FORMATION_MONSTERS = 0x61C33C     # 15 bytes x 645
SNES_FORMATIONS, FORMATIONS = 0x240, 0x285


def formations(g):
    """Advance's new formations, appended to the SNES tables."""
    d = os.path.join(HERE, "..", "assets", "data")
    for name, base, size in (("battle_prop", GBA_FORMATION_PROP, 4),
                             ("battle_monsters", GBA_FORMATION_MONSTERS, 15)):
        snes = open(os.path.join(d, "battle", name + ".bin"), "rb").read()
        assert len(snes) == SNES_FORMATIONS * size, name
        # sanity check: Advance only moved monsters in old formations
        same = sum(snes[i * size] == g[base + i * size] for i in range(SNES_FORMATIONS))
        assert same > SNES_FORMATIONS * 3 // 4, (name, same)
        os.makedirs(os.path.join(d, "battle_ex"), exist_ok=True)
        with open(os.path.join(d, "battle_ex", name + "_ex.bin"), "wb") as f:
            f.write(g[base + SNES_FORMATIONS * size:base + FORMATIONS * size])
    return FORMATIONS - SNES_FORMATIONS


GBA_TREASURE_PTRS = 0x62B2BC           # 432 words, then the 5-byte chests
GBA_TREASURE = 0x62B61C


def treasure(g):
    """Chests of maps $19f-$1af: TreasureProp offsets from the SNES list's end."""
    ptr = [g[GBA_TREASURE_PTRS + 2 * i] | g[GBA_TREASURE_PTRS + 2 * i + 1] << 8
           for i in range(432)]
    snes = open(os.path.join(HERE, "..", "assets", "data", "field", "treasure_prop.bin"),
                "rb").read()
    base = ptr[SNES_MAPS]
    assert base == len(snes) and g[GBA_TREASURE:GBA_TREASURE + base] == snes
    lines = [f"        .addr   TREASURE_PROP::SNES_END + {ptr[m] - base:4}  ; ${m:03x}"
             for m in range(SNES_MAPS, MAPS)]
    data = g[GBA_TREASURE + base:GBA_TREASURE + ptr[431]]       # 431 = end of the list
    write("treasure_ptrs.inc", "\n".join(lines) + "\n")
    with open(os.path.join(OUT, "treasure_prop_ex.bin"), "wb") as f:
        f.write(data)
    return len(data) // 5


GBA_RAND_BATTLE_GROUP = 0x711190       # 8 bytes x 256 (formation words)
GBA_SUB_BATTLE_GROUP = 0x712870        # 1 byte per map
GBA_EVENT_BATTLE_GROUP = 0x7FF88E      # 4 bytes x 256 (formation words)
EVENT_GROUPS_EX = range(0xA0, 0xD9)    # empty on the SNES


GBA_FORMATION_REWARD = 0x967E4         # (formation word, item word), formation 0 ends


def formation_reward(g):
    """Advance's item prizes for winning specific formations."""
    p = GBA_FORMATION_REWARD
    while g[p] | g[p + 1] << 8:
        f, item = g[p] | g[p + 1] << 8, g[p + 2] | g[p + 3] << 8
        assert SNES_FORMATIONS <= f < FORMATIONS and 0x100 <= item <= 0x10E, (f, item)
        p += 4
    d = os.path.join(HERE, "..", "assets", "data", "battle_ex")
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "formation_reward.bin"), "wb") as f:
        f.write(g[GBA_FORMATION_REWARD:p] + bytes(4))
    return (p - GBA_FORMATION_REWARD) // 4


GBA_ITEM_JUMP_THROW = 0x629CAA       # 1 + 256 SNES entries, then items $100-$10E
SNES_ITEM_JUMP_THROW = 0x110040       # d1/0040 in ff3us 1.1
NEW_ITEMS = 15


def item_jump_throw(g):
    """Jump/throw animation bytes of Advance's items $100-$10E."""
    van = os.path.join(HERE, "..", "vanilla", "ff3us-1.1.sfc")
    if os.path.exists(van):
        s = open(van, "rb").read()
        assert (g[GBA_ITEM_JUMP_THROW:GBA_ITEM_JUMP_THROW + 257]
                == s[SNES_ITEM_JUMP_THROW:SNES_ITEM_JUMP_THROW + 257]), "jump/throw table moved"
    p = GBA_ITEM_JUMP_THROW + 257
    d = os.path.join(HERE, "..", "assets", "data", "battle_ex")
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "item_jump_throw_ex.bin"), "wb") as f:
        f.write(g[p:p + NEW_ITEMS])
    return NEW_ITEMS


GBA_BESTIARY = 0x15CCC0                # 384 x (monster, battle bg, ...), display order
BESTIARY_COUNT, BESTIARY_ID_COUNT = 384, 0x200


def bestiary(g):
    """Advance's bestiary order (monster ids) and the reverse table."""
    ids = [g[p] | g[p + 1] << 8
           for p in range(GBA_BESTIARY, GBA_BESTIARY + 8 * BESTIARY_COUNT, 8)]
    assert len(set(ids)) == BESTIARY_COUNT and max(ids) < BESTIARY_ID_COUNT
    rev = [0xFFFF] * BESTIARY_ID_COUNT
    for n, i in enumerate(ids):
        rev[i] = n
    d = os.path.join(HERE, "..", "assets", "data", "battle_ex")
    os.makedirs(d, exist_ok=True)
    for name, words in (("bestiary.bin", ids), ("bestiary_rev.bin", rev)):
        with open(os.path.join(d, name), "wb") as f:
            f.write(b"".join(w.to_bytes(2, "little") for w in words))
    # battle background shown behind each picture (the same ids as the SNES)
    # bit 7: Advance shows "???" for the stats, steal and drops (record
    # byte 7 bit 4: Kefka)
    bgs = bytes(g[p + 2] for p in range(GBA_BESTIARY, GBA_BESTIARY + 8 * BESTIARY_COUNT, 8))
    assert max(bgs) < 0x38
    bgs = bytes(b | (0x80 if g[GBA_BESTIARY + 8 * n + 7] & 0x10 else 0)
                for n, b in enumerate(bgs))
    with open(os.path.join(d, "bestiary_bg.bin"), "wb") as f:
        f.write(bgs)
    # battle music Advance plays on each monster's page (record byte 3, the
    # SNES song ids; $58-$5a = Advance's three parts of Dancing Mad (the SNES
    # song $3b holds all three), $60 = its last part (SNES $50))
    gba_song = {0x58: 0x3B, 0x59: 0x3B, 0x5A: 0x3B, 0x60: 0x50}
    songs = bytes(gba_song.get(g[p + 3], g[p + 3])
                  for p in range(GBA_BESTIARY, GBA_BESTIARY + 8 * BESTIARY_COUNT, 8))
    assert 0 < min(songs) and max(songs) <= 0x54, sorted(set(songs))
    with open(os.path.join(d, "bestiary_song.bin"), "wb") as f:
        f.write(songs)
    return len(ids)


# bestiary labels (GBA text ids; 6094 is in the main bank, the rest in the
# menu bank)
BESTIARY_TEXT = (("BestTxtTitle", "menu", 226), ("BestTxtSlainAll", "main", 6094),
                 ("BestTxtSlain", "menu", 2469), ("BestTxtLevel", "menu", 2470),
                 ("BestTxtHp", "menu", 2471), ("BestTxtMp", "menu", 2472),
                 ("BestTxtAttack", "menu", 2473), ("BestTxtDefense", "menu", 2474),
                 ("BestTxtEvasion", "menu", 2475), ("BestTxtMagic", "menu", 2476),
                 ("BestTxtMagDef", "menu", 2477), ("BestTxtMagEva", "menu", 2478),
                 ("BestTxtGil", "menu", 2479), ("BestTxtExp", "menu", 2480),
                 ("BestTxtSteal", "menu", 2481), ("BestTxtDrops", "menu", 2482),
                 ("BestTxtBack", "menu", 2483), ("BestTxtMore", "menu", 2484),
                 ("BestTxtElem", "menu", 2485), ("BestTxtImmune", "menu", 2486),
                 ("BestTxtWeak", "menu", 2487), ("BestTxtAbsorb", "menu", 2488),
                 ("BestTxtNone", "menu", 2497),
                 ("BestTxtType", "menu", 2498), ("BestTxtHuman", "menu", 2499),
                 ("BestTxtUndead", "menu", 2500), ("BestTxtStatus", "menu", 2501),
                 ("BestTxtUnknown", "menu", 2513), ("BestTxtSelect", "menu", 2514),
                 ("CfgTxtAutoDash", "menu", 217))
BESTIARY_ELEM = range(2496, 2488, -1)   # element bits 0-7: fire ... water
BESTIARY_STATUS = range(2502, 2513)     # BestStatusTbl order: darkness ... stop
BESTIARY_ABBREV = {}
BESTIARY_ELEM_SIZE = 10                 # 9 characters + terminator
BESTIARY_STATUS_SIZE = 10
BESTIARY_TEXT_MAX = 20                  # widest line in the bestiary window


def menu_char_codes():
    """character -> SNES menu font code"""
    import json
    enc = {" ": 0xFF}
    tbl = json.load(open(os.path.join(HERE, "char_table", "text_en.json"), encoding="utf-8"))
    for k, v in tbl.items():
        for ch in (v if isinstance(v, list) else [v]):
            if len(ch) == 1:
                enc.setdefault(ch, int(k, 16))
    return enc


# music player: SNES song ids $01-$54 in order. Titles are Advance's (menu
# text 2515 + id) except these: songs Advance leaves untitled, and the ids
# where Advance's title belongs to another song ($3b, $3c: it moved Dancing
# Mad to new ids)
MUSIC_SONGS = [i for i in range(0x01, 0x55) if i != 0x51]    # $51: silence
MUSIC_OWN_TITLES = {0x1E: "Waterfall", 0x25: "Fanfare", 0x2C: "Grand Finale 1",
                    0x34: "The Day After", 0x36: "Catastrophe", 0x39: "Wind",
                    0x3A: "Windy Shores", 0x3B: "Dancing Mad 1-3",
                    0x3C: "Train Braking", 0x3F: "Running Chocobos",
                    0x40: "Dream of a Train", 0x48: "Fire and Explosion",
                    0x49: "Rising Cranes", 0x4A: "Burning House",
                    0x50: "Dancing Mad 5", 0x52: "Dancing Mad 4"}
MUSIC_TITLE_SIZE = 26                   # 25 characters + terminator


def music_text(g):
    """music player song titles, encoded for the SNES menu font"""
    import gba_text
    dec = gba_text.load_table(g, gba_text.MENU_FONT)
    ptrs = gba_text.strings(g, gba_text.MENU_BANK)
    enc = menu_char_codes()
    out = ["; music player song titles, generated by tools/gen_advance_events.py",
           "; from the user's FF6 Advance ROM: never commit", "",
           f"MUSIC_COUNT = {len(MUSIC_SONGS)}",
           f"MUSIC_TITLE_SIZE = {MUSIC_TITLE_SIZE}", "",
           "MusicSongTbl:"]
    out += [f"        .byte ${i:02x}" for i in MUSIC_SONGS]
    out += ["", "MusicTitleTbl:"]
    for i in MUSIC_SONGS:
        s = MUSIC_OWN_TITLES.get(i) or gba_text.decode(
            g, ptrs[2515 + i], dec, gba_text.MENU_END).strip()
        s = s.replace("&", "and")           # the menu font has no ampersand
        if not s or len(s) >= MUSIC_TITLE_SIZE:
            raise SystemExit(f"song {i:02x}: bad title {s!r}")
        missing = [ch for ch in s if ch not in enc]
        if missing:
            raise SystemExit(f"song {i:02x}: no menu glyph for {missing} in {s!r}")
        b = [enc[ch] for ch in s]
        b += [0] * (MUSIC_TITLE_SIZE - len(b))
        out.append("        .byte " + ",".join(f"${x:02x}" for x in b) + f"  ; {s}")
    d = os.path.join(HERE, "..", "assets", "data", "battle_ex")
    with open(os.path.join(d, "music_text.inc"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out) + "\n")
    return len(MUSIC_SONGS)


def bestiary_text(g):
    """Advance-only bestiary labels, encoded for the SNES menu font."""
    import gba_text
    banks = {"main": (gba_text.FONT, gba_text.BANK, gba_text.END),
             "menu": (gba_text.MENU_FONT, gba_text.MENU_BANK, gba_text.MENU_END)}
    tables = {}

    def text(bank, i):
        if bank not in tables:
            font, b, end = banks[bank]
            tables[bank] = (gba_text.load_table(g, font), gba_text.strings(g, b), end)
        dec, ptrs, end = tables[bank]
        s = gba_text.decode(g, ptrs[i], dec, end).strip()
        return BESTIARY_ABBREV.get(s, s)

    enc = menu_char_codes()

    def encode(s, size=None):
        if len(s) > (size - 1 if size else BESTIARY_TEXT_MAX):
            raise SystemExit(f"bestiary label too long: {s!r}")
        b = [enc[ch] for ch in s] + [0]
        b += [0] * ((size or 0) - len(b))
        return ",".join(f"${x:02x}" for x in b)

    out = ["; Advance-only bestiary labels, generated by tools/gen_advance_events.py",
           "; from the user's FF6 Advance ROM: never commit", ""]
    for label, bank, i in BESTIARY_TEXT:
        s = text(bank, i)
        out.append(f"{label}: .byte {encode(s)}  ; {s}")
    out.append("")
    out.append(f"BESTIARY_ELEM_SIZE = {BESTIARY_ELEM_SIZE}")
    out.append("BestTxtElemTbl:")
    for i in BESTIARY_ELEM:
        s = text("menu", i)
        out.append(f"        .byte {encode(s, BESTIARY_ELEM_SIZE)}  ; {s}")
    out.append("")
    out.append(f"BESTIARY_STATUS_SIZE = {BESTIARY_STATUS_SIZE}")
    out.append("BestTxtStatusTbl:")
    for i in BESTIARY_STATUS:
        s = text("menu", i)
        out.append(f"        .byte {encode(s, BESTIARY_STATUS_SIZE)}  ; {s}")
    d = os.path.join(HERE, "..", "assets", "data", "battle_ex")
    with open(os.path.join(d, "bestiary_text.inc"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out) + "\n")
    return len(BESTIARY_TEXT) + len(BESTIARY_ELEM) + len(BESTIARY_STATUS)


def battle_groups(g):
    """Advance's random battle groups $f0-$fa and the new maps' group ids."""
    d = os.path.join(HERE, "..", "assets", "data", "field")
    snes = open(os.path.join(d, "rand_battle_group.bin"), "rb").read()
    assert g[GBA_RAND_BATTLE_GROUP:GBA_RAND_BATTLE_GROUP + 0xF0 * 8] == snes[:0xF0 * 8]
    with open(os.path.join(OUT, "rand_battle_group_ex.bin"), "wb") as f:
        f.write(g[GBA_RAND_BATTLE_GROUP + 0xF0 * 8:GBA_RAND_BATTLE_GROUP + 0xFB * 8])
    sub = open(os.path.join(d, "sub_battle_group.bin"), "rb").read()
    assert g[GBA_SUB_BATTLE_GROUP:GBA_SUB_BATTLE_GROUP + SNES_MAPS] == sub[:SNES_MAPS]
    with open(os.path.join(OUT, "sub_battle_group_ex.bin"), "wb") as f:
        f.write(g[GBA_SUB_BATTLE_GROUP + SNES_MAPS:GBA_SUB_BATTLE_GROUP + MAPS])
    # event battle groups: Advance fills $a0-$d8 (bosses, Soul Shrine) and
    # leaves the others as on the SNES
    ev = open(os.path.join(d, "event_battle_group.bin"), "rb").read()
    a, b = EVENT_GROUPS_EX[0] * 4, (EVENT_GROUPS_EX[-1] + 1) * 4
    gba = g[GBA_EVENT_BATTLE_GROUP:GBA_EVENT_BATTLE_GROUP + len(ev)]
    assert gba[:a] == ev[:a] and gba[b:] == ev[b:], "event battle groups not found"
    assert not any(ev[a:b])
    with open(os.path.join(OUT, "event_battle_group_ex.bin"), "wb") as f:
        f.write(gba[a:b])
    return 0xFB - 0xF0


def ref_fn(dis, names):
    """Label expression for a GBA event offset (bits18: the 18-bit npc form)."""
    def ref(ev, bits18=False):
        if dis.is_new(ev):
            lab = f"Ev_{ev:05x}"
            return f"$030000 | .loword({lab})" if bits18 else lab
        # offset 0 (a return) is the same in both scripts
        so = 0 if ev == 0 else dis.external.get(ev, dis.al.snes(ev))
        if so is None:
            raise SystemExit(f"event {ev:05x} is in the SNES part but has no SNES offset")
        lab = "EventScript" if so == 0 else names.get(so, f"EventScript+${so:05x}")
        return f"({lab} - EventScript)" if bits18 else lab
    return ref


def npc_lines(r, ev, ref):
    """An npc record; npcs with byte 4 bit 7 set (special graphics) have no event."""
    if ev is None:
        return ["        .byte " + ", ".join(f"${v:02x}" for v in r)]
    return [f"        .faraddr {ref(ev, True)} | ${r[2] & 0xFC:02x}0000",
            "        .byte " + ", ".join(f"${v:02x}" for v in r[3:9])]


def snes_triggers():
    """{map: {(x, y)}} of the vanilla trigger lists."""
    out, m = {}, None
    for ln in open(os.path.join(HERE, "..", "src", "event", "event_trigger.asm")):
        a = re.search(r"array_label EVENT_TRIGGER, (\d+)", ln)
        if a:
            m = int(a[1])
        t = re.search(r"event_trigger \{(\d+), (\d+)\}", ln)
        if t and m is not None:
            out.setdefault(m, set()).add((int(t[1]), int(t[2])))
    return out


def snes_map_entries(tables, ref):
    """Triggers and npcs that Advance adds to SNES maps, appended to each map's
    list (snes_trigger_XXX.inc, snes_npc_XXX.inc). The GBA puts its npcs after
    the map's own, so the npc numbers in the events stay right."""
    old = snes_triggers()
    for m in SNES_EX_MAPS:
        trig, npc = [], []
        for kind, mp, info, ev in tables:
            if mp != m:
                continue
            if kind == "trigger":
                if tuple(info) in old.get(m, ()):
                    raise SystemExit(f"map {m:03x}: trigger {info} replaces a vanilla one")
                trig.append(f"        event_trigger {{{info[0]}, {info[1]}}}, {ref(ev)}")
            elif kind == "npc":
                npc += npc_lines(info[3], ev, ref)
        write(f"snes_trigger_{m:03x}.inc", "\n".join(trig) + "\n")
        write(f"snes_npc_{m:03x}.inc", "\n".join(npc) + "\n")


# events the GBA runs from code, not from a map table
CODE_EVENTS = (
    0x2EA66,    # event command $86: after Crusader, the "eight dragons" tablet
)
GBA_MAP_INIT = 0x710B90               # the SNES startup table, 3 bytes per map
GBA_SCRIPT = 0x7A0000                 # event script offset 0


def snes_map_init(g, tables, ref):
    """Startup events of the SNES maps in SNES_EX_MAPS. Advance's startup
    entries don't replace a map's own startup event: at map load the GBA builds
    `call <own event>`, `call <each Advance entry>` in RAM (the SNES builds only
    the first call, at $0624). MapInitEx_XXX does the same in event code."""
    vanilla = {}                                 # the vanilla table's labels
    src = os.path.join(MAIN, "src/event/map_init_event.asm")
    for ln in open(src):
        a = re.match(r"\s+map_init_ptr (\S+)\s+; \$([0-9a-f]{4}) //", ln)
        if a:
            vanilla[int(a[2], 16)] = a[1]
    out = []
    for m in SNES_EX_MAPS:
        evs = [ref(ev) for kind, mp, info, ev in tables if kind == "startup" and mp == m]
        if not evs:
            continue
        p = int.from_bytes(g[GBA_MAP_INIT + 3 * m:GBA_MAP_INIT + 3 * m + 3], "little")
        if g[GBA_SCRIPT + p] != 0xFE:            # the SNES skips an empty event
            if vanilla[m] == "EventReturn":
                raise SystemExit(f"map {m:03x}: the GBA has a startup event, vanilla has none")
            try:                                 # check it where the aligner can
                same = ref(p) == vanilla[m]
            except SystemExit:
                same = True
            if not same:
                raise SystemExit(f"map {m:03x}: GBA startup {ref(p)} is not {vanilla[m]}")
            evs.insert(0, vanilla[m])
        out.append(f"MapInitEx_{m:03x}:\n")
        out += [f"        call {ev}\n" for ev in evs]
        out.append("        return\n")
    return "".join(out)


def generate(gba_path=gd.GBA):
    gd.GBA = gba_path
    g, s = gd.load()
    print(f"{formation_reward(g)} formation prizes")
    print(f"{bestiary(g)} bestiary entries")
    print(f"{item_jump_throw(g)} item jump/throw animations")
    print(f"{bestiary_text(g)} bestiary labels")
    print(f"{music_text(g)} music player titles")
    print(f"{formations(g)} formations, {treasure(g)} chests, "
          f"{battle_groups(g)} random battle groups")
    tables = gd.ext_tables(g)
    entries = [e for e in tables if (SNES_MAPS <= e[1] < MAPS or e[1] in SNES_EX_MAPS)
               and e[3] is not None]
    dis = gd.Dis(g, s)
    for e in entries:
        dis.walk(e[3])
    for ev in CODE_EVENTS:
        dis.walk(ev)
        dis.targets[ev].add(ev)              # gets a label
    if dis.unknown:
        raise SystemExit(f"unknown event commands at {sorted(dis.unknown)[:8]}")

    buf = io.StringIO()
    gd.asm_listing(dis, entries, buf)
    code = buf.getvalue()
    for bad in ("GBA_UNMAPPED", "*** overlap", "*** unknown"):
        if bad in code:
            raise SystemExit(f"event listing has {bad}")
    ref = ref_fn(dis, gd.snes_event_symbols())
    init = {mp: ev for kind, mp, info, ev in tables if kind == "startup"}
    write("event_ex.asm", "; generated by tools/gen_advance_events.py\n"
          "        set_script_mode EVENT\n" + code + "\n" + snes_map_init(g, tables, ref))
    snes_map_entries(tables, ref)

    trig, npc, n_t, n_n = [], [], 0, 0
    for m in range(SNES_MAPS, MAPS):
        if m > SNES_MAPS:                # the $19f labels are in the .asm files
            trig.append(f"        array_label EVENT_TRIGGER, {m}")
            npc.append(f"        array_label NPC_PROP, {m}")
        for kind, mp, info, ev in tables:
            if mp != m:
                continue
            if kind == "trigger":
                trig.append(f"        event_trigger {{{info[0]}, {info[1]}}}, {ref(ev)}")
                n_t += 1
            elif kind == "npc":
                npc += npc_lines(info[3], ev, ref)
                n_n += 1
    write("event_trigger.inc", "\n".join(trig) + "\n")
    write("npc_prop.inc", "\n".join(npc) + "\n")

    lines = [f"        map_init_ptr {ref(init[m]) if m in init else 'EventReturn'}"
             f"        ; ${m:04x} // {m}" for m in EVENT_MAPS]
    write("map_init_event.inc", "\n".join(lines) + "\n")
    n_cmd = len(dis.ins) + len(dis.wins)
    print(f"{n_cmd} event commands, {n_t} event triggers, {n_n} npcs, "
          f"{sum(m in init for m in EVENT_MAPS)} startup events")


if __name__ == "__main__":
    generate(sys.argv[1] if len(sys.argv) > 1 else gd.GBA)
