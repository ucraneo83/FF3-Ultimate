#!/usr/bin/env python3
"""Content matrix: one row per FF6 Advance addition, three checks each.

  data     the port's ROM (build/en/rom/ff6-en.sfc, after the GBA patch list) holds
           the same bytes as Advance for that entry
  reached  where the game can give it: prize, event, chest, formation, encounter group,
           entrance (found in the port's own data)
  seen     evidence from a test (test/content_seen.txt, written by hand from TESTING.md
           and the test logs); "not yet" when there is none

Rows: the 15 items ($100-$10e), 39 monsters ($180-$1a6), 4 espers, 3 spells, the new
maps ($19f-$1ae) and the SNES maps Advance fills ($0de-$0e6), their chests, the new
formations ($240-$284) and the 27 achievements.

Writes docs/content_matrix.md. It holds no GBA bytes (only ids, names, yes/no).
Usage: python3 -I tools/content_matrix.py <ff6 advance.gba>
"""
import os
import re
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ROM = os.path.join(ROOT, "build", "en", "rom", "ff6-en.sfc")
DBG = os.path.join(ROOT, "build", "en", "rom", "ff6-en.dbg")

# GBA file offsets (docs/gba_map.md and the generators that read them)
G = dict(item=0x62CC64, mon=0x73798A, mon_items=0x71BB9C, mon_ctrl=0x726B86,
         mon_sketch=0x5F78EE, ai_ptrs=0x727FD8, genju=0x62A480, magic=0x62BC34,
         map_prop=0x6E1880, treasure_ptrs=0x62B2BC, treasure=0x62B61C,
         form_prop=0x61B928, form_mon=0x61C33C, rand_grp=0x711190, event_grp=0x7FF88E,
         sub_grp=0x712870, reward=0x967E4, colosseum=0x62A618)
NEW_ITEMS = range(0x100, 0x10F)
NEW_MONSTERS = range(0x180, 0x1A7)
NEW_GENJU = range(27, 31)                  # esper ids; give_genju takes attack id $36 + n
NEW_SPELLS = (0x36, 0x37, 0x38)            # GBA magic 54-56: Flood, Gravija, Valor
NEW_MAPS = list(range(0x19F, 0x1AF)) + list(range(0x0DE, 0x0E7))
NEW_FORMATIONS = range(0x240, 0x285)
# reached by code, not by data (checked by hand; see the files)
CODE_SOURCE = {
    "map:0de": "code: wagering Excalipoor at the Colosseum (src/ex/colosseum_ex.asm)",
    "map:0df": "code: after \"the end\" (src/field/event.asm, EventCmd_bb)",
    "map:0e0": "unused in both games (no entrance or map load in Advance either)",
    "map:1ad": "unused in both games (no entrance or map load in Advance either)",
    "formation:27f": "code: world map tile (63,192) after 10 Cactrots (src/ex/cactuar_ex.asm)",
}


def labels():
    out = {}
    for line in open(DBG):
        if line.startswith("sym\t") and "val=0x" in line:
            m = re.search(r'name="([^"]+)".*val=0x([0-9A-F]+)', line)
            if m:
                out.setdefault(m.group(1), int(m.group(2), 16))
    return out


def off(addr):
    return addr & 0x3FFFFF


def enum(name):
    src = open(os.path.join(ROOT, "src", "common", "const.inc")).read()
    b = src[src.index(f".enum {name}\n"):]
    b = b[:b.index(".endenum")]
    return {int(m.group(2), 16): m.group(1)
            for m in re.finditer(r"^\s+(\w+)\s+;= \$([0-9a-f]{2,4})\b", b, re.M)}


def yn(ok):
    return "same" if ok else "**DIFFERS**"


def main():
    g = open(sys.argv[1], "rb").read()
    r = open(ROM, "rb").read()
    L = labels()
    items, mons, attacks = enum("ITEM"), enum("MONSTER"), enum("ATTACK")
    seen = {}
    p = os.path.join(ROOT, "test", "content_seen.txt")
    for line in open(p, encoding="utf-8"):
        line = line.split("#", 1)[0].strip()
        if "|" in line:
            k, v = (x.strip() for x in line.split("|", 1))
            seen[k] = v
    ev = open(os.path.join(ROOT, "assets", "data", "field_ex", "event_ex.asm"), encoding="utf-8").read()

    def S(key):
        return seen.get(key, "not yet")

    # ---- formations: monsters, groups, event battles
    def formation(tbl, base, f):
        e = tbl[base + f * 15:base + f * 15 + 15]
        return [e[2 + k] | (((e[14] >> k) & 1) << 8) for k in range(6) if e[1] >> k & 1]
    pf, pm = off(L["BattleProp"]), off(L["BattleMonsters"])
    form_mons = {f: formation(r, pm, f) for f in range(0x285)}
    groups = {}                                  # formation -> where it can start
    rg, eg, sg = off(L["RandBattleGroup"]), off(L["EventBattleGroup"]), off(L["SubBattleGroup"])
    sub = {m: r[sg + m] for m in range(0x1B0)}
    for grp in range(256):
        for k in range(4):
            w = struct.unpack_from("<H", r, rg + grp * 8 + k * 2)[0]
            fs = [w & 0x7FFF] if not w & 0x8000 else [(w & 0x7FFF) + i for i in range(4)]
            maps = [m for m in NEW_MAPS if sub[m] == grp and m >= 0x19F]
            for f in fs:
                if maps:
                    groups.setdefault(f, set()).add("random on map " + ",".join(f"${m:03x}" for m in maps))
    for m in re.finditer(r"^\s+battle\s+(\$[0-9a-f]+|\d+)\b", ev, re.M):
        v = m.group(1)
        grp = int(v[1:], 16) if v.startswith("$") else int(v)
        for k in range(2):
            f = struct.unpack_from("<H", r, eg + grp * 4 + k * 2)[0] & 0x7FFF
            groups.setdefault(f, set()).add(f"event group ${grp:02x}")
    for m in re.finditer(r"battle_ex\s+\$([0-9a-f]{3})", ev):
        groups.setdefault(int(m.group(1), 16), set()).add("event battle")

    # ---- chests of the new maps: items with the 9th bit (switch bit $0400)
    tp, td = off(L["TreasurePropPtrs"]), off(L["TreasureProp"])
    chest_items = {}
    for m in NEW_MAPS:
        a, b = (struct.unpack_from("<H", r, tp + m * 2 + k)[0] for k in (0, 2))
        for e in range(a, b, 5):
            sw = struct.unpack_from("<H", r, td + e + 2)[0]
            if sw & 0x4000:                      # item chest
                chest_items.setdefault(r[td + e + 4] | ((sw >> 10) & 1) << 8, []).append(m)

    # ---- prizes
    rw = off(L["FormationReward"])
    prize = {}
    while struct.unpack_from("<H", r, rw)[0]:
        f, it = struct.unpack_from("<HH", r, rw)
        prize.setdefault(it, []).append(f)
        rw += 4

    out = ["# Content matrix: FF6 Advance additions in the port",
           "",
           "Generated by `tools/content_matrix.py` (port ROM against the user's Advance ROM; "
           "`test/content_seen.txt` for the last column). Do not edit by hand.",
           "",
           "- **data**: the port's ROM has Advance's bytes for the entry.",
           "- **reached**: where the port's own data can give it.",
           "- **seen**: test evidence; \"not yet\" when none.",
           ""]

    # ---- items
    ip = off(L["ItemProp"])
    out += ["## Items", "", "| id | item | data | reached | seen |", "|---|---|---|---|---|"]
    for i in NEW_ITEMS:
        same = r[ip + i * 30:ip + i * 30 + 30] == g[G["item"] + i * 30:G["item"] + i * 30 + 30]
        how = [f"prize for formation ${f:03x}" for f in prize.get(i, [])]
        how += [f"chest on map ${m:03x}" for m in chest_items.get(i, [])]
        if re.search(rf"give_item_hi\s+{items[i]}\b", ev):
            how.append("event (give_item_hi)")
        out.append(f"| ${i:03x} | {items[i]} | {yn(same)} | {'; '.join(how) or '**none found**'} | {S('item:' + items[i])} |")

    # ---- monsters
    mp, mi, mc, ms = (off(L[n]) for n in ("MonsterProp", "MonsterItems", "MonsterControl", "MonsterSketch"))
    ap, ai = off(L["AIScriptPtrs"]), off(L["AIScript"])
    gptr = struct.unpack_from("<423H", g, G["ai_ptrs"])
    gbase = G["ai_ptrs"] + 423 * 2
    srt = sorted(set(gptr))
    out += ["", "## Monsters", "", "| id | monster | data | reached | seen |", "|---|---|---|---|---|"]
    for m in NEW_MONSTERS:
        ok = (r[mp + m * 32:mp + m * 32 + 32] == g[G["mon"] + m * 32:G["mon"] + m * 32 + 32]
              and r[mi + m * 4:mi + m * 4 + 4] == g[G["mon_items"] + m * 4:G["mon_items"] + m * 4 + 4]
              and r[mc + m * 4:mc + m * 4 + 4] == g[G["mon_ctrl"] + m * 4:G["mon_ctrl"] + m * 4 + 4]
              and r[ms + m * 2:ms + m * 2 + 2] == g[G["mon_sketch"] + m * 2:G["mon_sketch"] + m * 2 + 2])
        p0 = gptr[m]
        nxt = [q for q in srt if q > p0]
        n = (nxt[0] - p0) if nxt else 64
        rp = struct.unpack_from("<H", r, ap + m * 2)[0]
        ok_ai = r[ai + rp:ai + rp + n] == g[gbase + p0:gbase + p0 + n]
        fs = [f for f in range(0x285) if m in form_mons[f]]
        how = sorted({x for f in fs for x in groups.get(f, ())})
        where = f"formation {', '.join(f'${f:03x}' for f in fs)}" if fs else "**no formation**"
        if how:
            where += " (" + "; ".join(how) + ")"
        data = yn(ok) + ("" if ok_ai else ", AI **DIFFERS**")
        out.append(f"| ${m:03x} | {mons[m]} | {data} | {where} | {S('monster:' + mons[m])} |")

    # ---- espers and spells
    gp = off(L["GenjuProp"])
    out += ["", "## Espers", "", "| id | esper (attack name) | data | reached | seen |", "|---|---|---|---|---|"]
    for k in NEW_GENJU:
        same = r[gp + k * 11:gp + k * 11 + 11] == g[G["genju"] + k * 11:G["genju"] + k * 11 + 11]
        name = attacks.get(0x36 + k, f"${0x36 + k:02x}")
        how = "event (give_genju)" if re.search(rf"give_genju\s+{name}\b", ev) else "**none found**"
        out.append(f"| {k} | {name} | {yn(same)} | {how} | {S(f'esper:{k}')} |")
    sp = off(L["SpellExProp"]) if "SpellExProp" in L else None
    out += ["", "## Spells", "", "| id | spell | data | reached | seen |", "|---|---|---|---|---|"]
    names = {0x36: "Flood", 0x37: "Gravija", 0x38: "Valor"}
    for k, s in enumerate(NEW_SPELLS):
        same = sp is not None and r[sp + k * 14:sp + k * 14 + 14] == g[G["magic"] + (54 + k) * 14:G["magic"] + (55 + k) * 14]
        teach = [j for j in NEW_GENJU if s in r[gp + j * 11 + 1:gp + j * 11 + 10:2]]
        how = "taught by esper " + ", ".join(str(j) for j in teach) if teach else "**no esper teaches it**"
        out.append(f"| ${s:02x} | {names[s]} | {yn(same)} | {how} | {S('spell:' + names[s])} |")

    # ---- maps and chests
    mpp = off(L["MapProp"])
    ent = set()
    main_ev = open(os.path.join(ROOT, "src", "event", "event_main.asm"), encoding="utf-8").read()
    for text in (ev, main_ev):
        for m in re.finditer(r"load_map\s+(\$[0-9a-f]+|\d+)\b", text):
            v = m.group(1)
            ent.add((int(v[1:], 16) if v.startswith("$") else int(v)) & 0x1FF)
    lp, ld = off(L["LongEntrancePtrs"]), off(L["LongEntrance"])
    sp_, sd = off(L["ShortEntrancePtrs"]), off(L["ShortEntrance"])
    for ptrs, data, size, at, n in ((sp_, sd, 6, 2, 0x200), (lp, ld, 7, 3, 0x200)):
        pt = [struct.unpack_from("<H", r, ptrs + i * 2)[0] for i in range(n + 1)]
        for i in range(n):
            for e in range(pt[i], pt[i + 1], size):
                ent.add(struct.unpack_from("<H", r, ptrs + e + at)[0] & 0x1FF)   # offsets from the pointer table
    tp, td = off(L["TreasurePropPtrs"]), off(L["TreasureProp"])
    gtp = [struct.unpack_from("<H", g, G["treasure_ptrs"] + i * 2)[0] for i in range(432)]
    out += ["", "## Maps and chests", "", "| map | data | reached | chests (data) | seen |", "|---|---|---|---|---|"]
    for m in NEW_MAPS:
        same = r[mpp + m * 33:mpp + m * 33 + 33] == g[G["map_prop"] + m * 33:G["map_prop"] + m * 33 + 33]
        how = CODE_SOURCE.get(f"map:{m:03x}") or ("entrance or event load" if m in ent else "**no entrance found**")
        a, b = (struct.unpack_from("<H", r, tp + m * 2 + k)[0] for k in (0, 2))
        ga, gb = gtp[m], gtp[m + 1]
        n = (b - a) // 5
        ch = f"{n}, {yn(r[td + a:td + b] == g[G['treasure'] + ga:G['treasure'] + gb])}" if n or gb > ga else "0"
        out.append(f"| ${m:03x} | {yn(same)} | {how} | {ch} | {S(f'map:{m:03x}')} |")

    # ---- formations
    out += ["", "## Formations", "", "| id | monsters | data | reached | seen |", "|---|---|---|---|---|"]
    for f in NEW_FORMATIONS:
        same = (r[pf + f * 4:pf + f * 4 + 4] == g[G["form_prop"] + f * 4:G["form_prop"] + f * 4 + 4]
                and r[pm + f * 15:pm + f * 15 + 15] == g[G["form_mon"] + f * 15:G["form_mon"] + f * 15 + 15])
        ms_ = ", ".join(mons.get(x, f"${x:03x}") for x in sorted(set(form_mons[f])))
        how = "; ".join(sorted(groups.get(f, ()))) or CODE_SOURCE.get(f"formation:{f:03x}") or "**not in any group or event**"
        out.append(f"| ${f:03x} | {ms_} | {yn(same)} | {how} | {S(f'formation:{f:03x}')} |")

    # ---- achievements
    out += ["", "## Achievements", "", "| # | achievement | data | reached | seen |", "|---|---|---|---|---|"]
    ach = os.path.join(ROOT, "assets", "achievements", "achievements.txt")
    for k, line in enumerate(l for l in open(ach, encoding="utf-8") if l.strip() and not l.startswith("#")):
        name = line.split("|")[0].strip()
        out.append(f"| {k + 1} | {name} | Steam list (not in Advance) | unlock check in the port | {S(f'achievement:{k + 1}')} |")

    text = "\n".join(out) + "\n"
    open(os.path.join(ROOT, "docs", "content_matrix.md"), "w", encoding="utf-8").write(text)
    bad = text.count("**")
    print(f"docs/content_matrix.md: {len(out)} lines, {bad // 2} flagged cells")


if __name__ == "__main__":
    main()
