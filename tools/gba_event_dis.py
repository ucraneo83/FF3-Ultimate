#!/usr/bin/env python3
"""Disassemble FF6 Advance (GBA) event code reachable from Advance's per-map
extension tables (triggers, NPCs, startup events).

The GBA keeps the SNES event format.  The script starts at GBA file offset
0x7A0000 and event addresses are offsets into it, the same as SNES addresses
relative to CA0000.  The first part of the script is the SNES script with small
shifts; Advance's new code follows it.

Reads the user's own GBA ROM; output goes under build/ (never commit it).

Usage: python3 -I gba_event_dis.py [--maps 19F-1AE] [--all] [--survey] [--listing]
"""
import argparse
import os
MAIN = os.environ.get("FF6_MAIN", os.path.expanduser("~/ff6-main"))   # vanilla (main branch) build, see tools/build_gba.sh
import re
import sys
from collections import Counter, defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ff6_event as fe  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
GBA = os.path.expanduser("~/ff6a.gba")
SNES = os.path.join(MAIN, "build/en/rom/ff6-en.sfc")
SCRIPT = 0x7A0000
TRIG = (0x303AC, 0x30DEC)
NPC = (0x30DEE, 0x3122E)
INIT = 0x3123A
NEW_MAPS = range(0x19F, 0x1AF)
SNES_SIZE = 0x2E600

# Advance commands in opcodes the SNES leaves unused
#   $69 ff bb ww ww  battle, 16-bit formation id w, background b (ff = flags?)
#   $e5 nn / $e6 nn  set / clear extended event bit nn (tested as switch $4000+nn)
GBA_LEN = {0x66: 1, 0x67: 1, 0x68: 2, 0x69: 5, 0x83: 3, 0xE5: 2, 0xE6: 2}


def gba_len(d, p, nchoice):
    return GBA_LEN.get(d[p]) or fe.ev_len(d, p, nchoice)


def load():
    g = open(GBA, "rb").read()
    s = open(os.path.join(MAIN, "build/en/rom/ff6-en.sfc"), "rb").read()
    return g, s[0x0A0000:0x0A0000 + SNES_SIZE]


def ext_tables(g):
    """Entries of Advance's extension tables: (kind, map, info, event)."""
    out = []
    for o in range(TRIG[0], TRIG[1], 8):
        m = g[o] | g[o + 1] << 8
        ev = g[o + 4] | g[o + 5] << 8 | g[o + 6] << 16
        out.append(("trigger", m, (g[o + 2], g[o + 3]), ev))
    for o in range(NPC[0], NPC[1], 11):
        n = g[o:o + 9]
        m = g[o + 9] | g[o + 10] << 8
        if m == 0 and not any(n):
            break
        # byte 4 bit 7: special-graphics npc; bytes 0-2 are vram/master data
        ev = None if n[4] & 0x80 else n[0] | n[1] << 8 | (n[2] & 3) << 16
        out.append(("npc", m, (n[4] & 0x7F, n[5] & 0x3F, n[6], bytes(n)), ev))
    o = INIT
    while True:
        m = g[o] | g[o + 1] << 8
        ev = g[o + 2] | g[o + 3] << 8 | g[o + 4] << 16
        if m == 0xFFFF or (m == 0 and ev == 0) or m > 0x1FF:
            break
        out.append(("startup", m, None, ev))
        o += 6
    return out


def choice_counts():
    """Choices per GBA dialogue id ({139} is the GBA choice code)."""
    path = os.path.join(HERE, "..", "build", "p0", "gba_dlg_all.txt")
    n, text = {}, {}
    for ln in open(path, encoding="utf-8"):
        i, _, t = ln.rstrip("\n").partition("\t")
        n[int(i)] = t.count("{139}")
        text[int(i)] = t
    return n, text


class Aligner:
    """Map an offset in the SNES part of the GBA script to the SNES offset."""
    K = 16

    def __init__(self, s, g):
        self.s, self.g = s, g
        idx = {}
        for p in range(len(s) - self.K):
            k = s[p:p + self.K]
            idx[k] = -1 if k in idx else p
        self.idx = idx

    def snes(self, t):
        g = self.g
        for back in range(0, 48):
            q = SCRIPT + t - back
            p = self.idx.get(g[q:q + self.K], -1)
            if p >= 0:
                cand = p + back
                if g[SCRIPT + t:SCRIPT + t + 4] == self.s[cand:cand + 4]:
                    return cand
        return None


class Dis:
    def __init__(self, g, s):
        self.g, self.s = g, s
        self.d = g[SCRIPT:]
        self.nch, self.text = choice_counts()
        self.ins = {}            # offset -> (op, length, last_dlg)   EVENT mode
        self.wins = {}           # offset -> (mode, op, length)       WORLD/VEHICLE
        self.wstack = []
        self.targets = defaultdict(set)   # target -> {from offsets}
        self.unknown = {}        # offset -> op
        self.external = {}       # GBA offset (SNES part) -> SNES offset or None
        self.al = Aligner(s, g)
        self.new_start = self.find_new_start()

    def find_new_start(self):
        """First offset after the SNES part: the end of the last aligned run."""
        t = SNES_SIZE - 0x400
        while t < SNES_SIZE + 0x400:
            if self.al.snes(t) is None and self.al.snes(t + 64) is None:
                break
            t += 16
        while t > 0 and self.al.snes(t - 1) is None:
            t -= 1
        return t

    def is_new(self, t):
        return t >= self.new_start

    def walk_world(self, p, mode, stack, last):
        """World/vehicle script from p; returns when it ends or goes back to
        EVENT mode (then pushes the continuation)."""
        d = self.d
        while p not in self.wins and p not in self.ins:
            op = d[p]
            n = (fe.world_len if mode == "WORLD" else fe.vehicle_len)(d, p)
            if n is None:
                self.unknown[p] = op
                return
            self.wins[p] = (mode, op, n)
            if 0xB0 <= op <= 0xBF:
                t = d[p + n - 3] | d[p + n - 2] << 8 | d[p + n - 1] << 16
                self.targets[t].add(p)
                self.wstack.append((t, mode))
            if op == 0xFF:
                return
            if op in (0xD2, 0xD3):
                nm = fe.map_load_mode(op, d, p, mode)
                if nm == "EVENT":
                    stack.append((p + n, last))
                    return
                mode = nm
            p += n

    def walk(self, start):
        if start is None:                # special npc: no event
            return
        stack = [(start, None)]
        while stack or self.wstack:
            if not stack:
                t, mode = self.wstack.pop()
                self.walk_world(t, mode, stack, None)
                continue
            p, last = stack.pop()
            while True:
                if not self.is_new(p):
                    self.external.setdefault(p, self.al.snes(p))
                    break
                if p in self.ins or p in self.wins:
                    break
                d = self.d
                if p + 8 > len(d):
                    self.unknown[p] = -1
                    break
                op = d[p]
                if op in (0x48, 0x4B):
                    last = (d[p + 1] | d[p + 2] << 8) & 0x3FFF
                n = gba_len(d, p, self.nch.get(last))
                if n is None:
                    self.unknown[p] = op
                    break
                self.ins[p] = (op, n, last)
                for o, mask in fe.addr_operands(d, p, n):
                    t = (d[p + o] | d[p + o + 1] << 8 | d[p + o + 2] << 16) & mask
                    self.targets[t].add(p)
                    stack.append((t, last))
                if op < 0x35:
                    offs, _ = fe.obj_addr_operands(d, p + 2, d[p + 1] & 0x7F)
                    for o in offs:
                        q = p + 2 + o
                        t = d[q] | d[q + 1] << 8 | d[q + 2] << 16
                        self.targets[t].add(p)
                        stack.append((t, last))
                if op in (0xFE, 0xFF, 0xB6):
                    break
                if op in (0x6A, 0x6B) and fe.map_load_mode(op, d, p, "EVENT") != "EVENT":
                    self.walk_world(p + n, fe.map_load_mode(op, d, p, "EVENT"), stack, last)
                    break
                p += n


def survey(dis, entries):
    d = dis.d
    ops = Counter()
    dlg_new, dlg_old = Counter(), Counter()
    battles, items, genju, songs, maps, shops = (Counter() for _ in range(6))
    sw_set, sw_clr, sw_test, bsw = Counter(), Counter(), Counter(), Counter()
    formations, bgs, xsw_set, xsw_clr = Counter(), Counter(), Counter(), Counter()
    for p, (op, n, _) in dis.ins.items():
        ops[op] += 1
        b = d[p:p + n]
        if op in (0x48, 0x4B):
            i = (b[1] | b[2] << 8) & 0x3FFF
            (dlg_new if i >= 3084 else dlg_old)[i] += 1
        elif op in (0x4C, 0x4D):
            battles[b[1]] += 1
        elif op == 0x69:
            formations[b[3] | b[4] << 8] += 1
            bgs[(b[1], b[2])] += 1
        elif op in (0xE5, 0xE6):
            (xsw_set if op == 0xE5 else xsw_clr)[b[1]] += 1
        elif op in (0x80, 0x81):
            items[(op, b[1])] += 1
        elif op in (0x86, 0x87):
            genju[(op, b[1])] += 1
        elif op in (0xEF, 0xF0, 0xF1):
            songs[b[1] & 0x7F] += 1
        elif op in (0x6A, 0x6B, 0x6C):
            maps[(b[1] | b[2] << 8) & 0x1FF] += 1
        elif op == 0x79:
            maps[b[2] | b[3] << 8] += 1
        elif op == 0x9B:
            shops[b[1]] += 1
        elif 0xD0 <= op <= 0xDD:
            sw = (op - 0xD0) // 2 * 0x100 + b[1]
            (sw_set if op % 2 == 0 else sw_clr)[sw] += 1
        elif 0xC0 <= op <= 0xCF:
            for k in range((op & 7) + 1):
                w = b[1 + 2 * k] | b[2 + 2 * k] << 8
                sw_test[w & 0x7FFF] += 1
        elif op == 0xBC:
            sw_test[(b[1] | b[2] << 8) & 0x7FFF] += 1
        elif op in (0xB7, 0xB8, 0xB9):
            bsw[(op, b[1])] += 1
        elif op < 0x35:
            q, end = p + 2, p + 2 + (b[1] & 0x7F)
            while q < end:
                o = d[q]
                if 0xE1 <= o <= 0xE6:
                    sw = (o - 0xE1) % 3 * 0x100 + d[q + 1]
                    (sw_set if o <= 0xE3 else sw_clr)[sw] += 1
                q += fe.obj_len(o)

    def h(c):
        return " ".join(f"{k:02X}:{v}" for k, v in sorted(c.items()))

    def hx(c, w=3):
        return " ".join(f"{k:0{w}X}" for k in sorted(c))
    print("new-code start:", hex(dis.new_start))
    print("instructions:", len(dis.ins), " unknown ops:",
          sorted((hex(p), hex(o)) for p, o in dis.unknown.items())[:40], len(dis.unknown))
    print("opcodes:", h(ops))
    print("unused-on-SNES opcodes used:",
          {f"{o:02X}": c for o, c in ops.items() if o >= 0x35 and fe.ev_len(bytes([o, 0, 0, 0, 0]), 0, 1) is None})
    print("dialogue new:", len(dlg_new), "ids", min(dlg_new or [0]), "-", max(dlg_new or [0]),
          " old (SNES ids):", len(dlg_old), hx(dlg_old, 4))
    print("battles ($4c/$4d event battle group ids):", hx(battles, 2))
    print("$69 formations:", len(formations), hx(formations), " flags/bg:", sorted(bgs))
    print("extended bits set:", hx(xsw_set, 2))
    print("extended bits cleared:", hx(xsw_clr, 2))
    print("items:", " ".join(f"{'give' if o == 0x80 else 'take'}:{i:02X}" for o, i in sorted(items)))
    print("espers:", " ".join(f"{'give' if o == 0x86 else 'take'}:{i:02X}" for o, i in sorted(genju)))
    print("songs:", hx(songs, 2), " shops:", hx(shops, 2))
    print("maps loaded:", hx(maps))
    print("switches set:", hx(sw_set))
    print("switches cleared:", hx(sw_clr))
    print("switches tested:", hx(sw_test))
    print("battle switches:", sorted(bsw))
    ext = Counter(v is None for v in dis.external.values())
    print("calls/jumps into the SNES part:", len(dis.external), " unaligned:", ext[True],
          sorted(hex(k) for k, v in dis.external.items() if v is None)[:20])
    print("SNES targets:", " ".join(f"{k:05X}->{v:05X}" for k, v in sorted(dis.external.items()) if v is not None and k != v)[:2000])


def snes_event_symbols():
    """SNES event-script offset -> label name, from the vanilla debug info."""
    kv = re.compile(r'(\w+)=("[^"]*"|[^,]+)')
    names = {}
    dbg = os.path.join(MAIN, "build/en/rom/ff6-en.dbg")
    for ln in open(dbg):
        if not ln.startswith("sym\t") or "type=lab" not in ln:
            continue
        f = dict(kv.findall(ln.strip()))
        v = int(f["val"], 16)
        n = f["name"].strip('"')
        if 0xCA0000 <= v < 0xCA0000 + SNES_SIZE and not n.startswith("@"):
            o = v - 0xCA0000
            if o not in names or (names[o].startswith("_") and not n.startswith("_")):
                names[o] = n
    return names


def asm_listing(dis, entries, out, roundtrip=False):
    """roundtrip: lay runs out at their GBA offsets (.res gaps) and point
    SNES-part targets at their GBA offsets, for a byte-exact re-assembly test."""
    import ff6_event_asm as fa
    enums = fa.Enums(os.path.expanduser("~/ff6/build/en/rom/ff6-en.dbg"),
                     ["EVENT_OBJ", "CHAR", "MAP_SPRITE_GFX", "MAP_SPRITE_PAL", "MAP_SPRITE_FRAME",
                      "SONG", "ITEM", "ATTACK", "SHOP", "BATTLE_BG"])
    snes_names = snes_event_symbols()
    entry_note = defaultdict(list)
    for kind, m, info, ev in entries:
        where = "" if kind == "startup" else (f" ({info[0]},{info[1]})")
        entry_note[ev].append(f"{kind} map ${m:03x}{where}")
    labels = set(dis.targets) | set(entry_note)

    def label(t):
        return f"Ev_{t:05x}" if dis.is_new(t) and t in labels else None

    def ext_label(t):
        if dis.is_new(t):
            return f"Ev_{t:05x}"
        if roundtrip:
            return f"EventScript+${t:05x}"
        so = dis.external.get(t, dis.al.snes(t))
        if so is None:
            return f"GBA_UNMAPPED_{t:05x}"
        return snes_names.get(so, f"EventScript+${so:05x}")
    em = fa.Emitter(dis.d, enums, label, ext_label, dis.text)
    em.prepare([p for p, v in dis.ins.items() if v[0] < 0x35])
    prev_end, mode = None, "EVENT"
    allp = {p: ("EVENT",) + v[:2] for p, v in dis.ins.items()}
    allp.update({p: v for p, v in dis.wins.items()})
    for p in sorted(allp):
        pm, op, n = allp[p]
        if prev_end is not None and prev_end > p:
            out.write(f"; *** overlap: {p:05x} decoded inside the previous command\n")
            continue
        if prev_end != p:
            out.write("\n; " + "-" * 70 + "\n")
            if prev_end is not None and prev_end < p:
                out.write(f"; (GBA {prev_end:05x}-{p - 1:05x}: {p - prev_end} bytes not reached)\n")
            if roundtrip and prev_end is not None:
                out.write(f"        .res ${p - prev_end:x}, 0\n")
        if pm != mode:
            out.write(f"        set_script_mode {pm}\n")
            mode = pm
        if p in labels:
            for note in entry_note.get(p, []):
                out.write(f"; {note}\n")
            out.write(f"Ev_{p:05x}:\n")
        if pm == "EVENT":
            lines = em.cmd(p, n)
        else:
            lines = em.world_cmd(p, n, pm)
        for line in lines:
            out.write("        " + line + "\n")
        if p in dis.unknown:
            out.write(f"        ; *** unknown op ${dis.unknown[p]:02x}\n")
        prev_end = p + n
        if prev_end in dis.unknown:
            out.write(f"        ; *** unknown op ${dis.unknown[prev_end]:02x} at {prev_end:05x}: "
                      f"{dis.d[prev_end:prev_end + 8].hex(' ')}\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--maps", default="19F-1AE", help="map range, e.g. 19F-1AE or 1A0")
    ap.add_argument("--all", action="store_true", help="every extension-table entry")
    ap.add_argument("--entries", action="store_true", help="print the entry points")
    ap.add_argument("--asm", help="write a macro-syntax listing to this file")
    ap.add_argument("--no-survey", action="store_true")
    ap.add_argument("--tables", help="write the extension-table entries as JSON")
    args = ap.parse_args()
    g, s = load()
    if args.tables:
        import json
        rows = []
        for kind, mp, info, ev in ext_tables(g):
            r = {"kind": kind, "map": mp, "event": ev}
            if kind == "trigger":
                r.update(x=info[0], y=info[1])
            elif kind == "npc":
                r.update(x=info[0], y=info[1], gfx=info[2], raw=info[3].hex(),
                         special=ev is None)
            rows.append(r)
        with open(args.tables, "w") as f:
            json.dump(rows, f, indent=1)
        print(f"{len(rows)} extension-table entries -> {args.tables}")
    lo, _, hi = args.maps.partition("-")
    lo = int(lo, 16)
    hi = int(hi or "%x" % lo, 16)
    entries = [e for e in ext_tables(g) if args.all or lo <= e[1] <= hi]
    dis = Dis(g, s)
    for kind, m, info, ev in entries:
        if args.entries:
            print(f"{kind:8} map {m:03X} {info if kind != 'npc' else info[:3]} event {ev:05X}")
        dis.walk(ev)
    if not args.no_survey:
        survey(dis, entries)
    if args.asm:
        with open(args.asm, "w", encoding="utf-8") as f:
            asm_listing(dis, entries, f)


if __name__ == "__main__":
    main()
