#!/usr/bin/env python3
"""Import FF6 Advance (GBA) text into SNES text files.

Usage: python3 -I tools/gba_text_import.py <ff6 advance.gba> [name...]

Scope (user, 2026-12-04: the whole GBA script in the end): with no list names, the
EXCLUSIVE lists are imported. The names (NAMES, shortened to the SNES field sizes), the
field dialogue, the battle text and the descriptions are whole GBA lists; the other
lists only give the entries assets/text_ex appends their GBA text and keep the SNES text
for the rest.
--all imports whole lists instead.

For each list <name>, reads the SNES list (assets/text/<name>.en.txt plus
assets/text_ex/<name>.en.txt, merged) for its headers and labels, replaces the
entries with the GBA string of the same index (converted to SNES escapes, names
shortened to the SNES field size) and writes assets/text_gba/<name>.en.txt.
The Makefile prefers that file over the SNES list (see tools/merge_text_ex.py).

The output is game text from the user's own ROM: it is not tracked by git.
"""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
sys.path.insert(0, HERE)

import gba_short_names  # noqa: E402
import gba_text  # noqa: E402
from snes_text_width import line_width  # noqa: E402

# list name -> GBA index of entry 0, kind, options
LISTS = {
    "monster_dlg": dict(base=3685, kind="msg"),
    # battle event dialogue goes in the bottom dialogue window, except the entries the
    # battle event scripts show in the top window ("battle_dlg ..., TOP")
    "battle_dlg": dict(base=4014, kind="msg", window="bottom",
                       top={"SABIN_INTRO_9", "BATTLE_DLG_223", "BATTLE_DLG_224",
                            "BATTLE_DLG_226"}),
    "attack_msg": dict(base=4270, kind="msg"),
    "monster_special_name": dict(base=3262, kind="name",
                                 short=gba_short_names.MONSTER_SPECIAL_NAME),
    # SNES field size kept: longer GBA names use the short forms in gba_short_names
    "monster_name": dict(base=5670, kind="name", short=gba_short_names.MONSTER_NAME),
    "magic_name": dict(base=5101, kind="name", short=gba_short_names.MAGIC_NAME),
    # the GBA list starts at Siren; Ramuh/Ifrit/Shiva keep their (same) SNES names
    "genju_name": dict(base=5155, kind="name", keep={0, 1, 2}, count=27,
                       short=gba_short_names.GENJU_NAME,
                       # the 4 GBA-only espers: Advance's table of 8-byte names (A=$20)
                       fixed_ids={k: (0x79C570, 8, k) for k in range(27, 31)}),
    "genju_attack_name": dict(base=5357, kind="name", count=27,
                              short=gba_short_names.GENJU_ATTACK_NAME),
    "item_name": dict(base=4558, kind="name", short=gba_short_names.ITEM_NAME),
    "attack_name": dict(base=5182, kind="name", short=gba_short_names.ATTACK_NAME),
    "bushido_name": dict(base=5093, kind="name", count=8),
    "dance_name": dict(base=5384, kind="name", count=8, short=gba_short_names.DANCE_NAME),
    "battle_cmd_name": dict(base=5581, kind="name", short=gba_short_names.BATTLE_CMD_NAME),
    # not in the GBA text bank: a table of 6-byte names (A=$20 encoding) at 0x799e8e;
    # it has 7 extra empty entries before the Kefkas (SNES entry 34 = GBA 41) and ends
    # at GBA 63; SNES 57-63 repeat SNES 50-56 (Reiker...Ho), which are GBA 57-63
    "char_name": dict(kind="fixed", offset=0x799E8E, size=6,
                      index=lambda k: k if k < 34 else k + 7 if k < 57 else k),
}


# field dialogue: the whole GBA script (user, 2026-12-04; S2 2026-12-05), in the default run
LISTS["dlg"] = dict(base=0, kind="dlg", whole=True)
# menu text bank (gba_text.MENU_BANK): descriptions re-wrapped to the SNES window
# (<lines> lines of DESC_WIDTH px), names; GBA-only entries without text there keep text_ex
LISTS.update({
    "item_desc": dict(bank="menu", base=1529, kind="desc", lines=2),
    "magic_desc": dict(bank="menu", base=1800, kind="desc", lines=2, count=54),
    "lore_desc": dict(bank="menu", base=1505, kind="desc", lines=2),
    "bushido_desc": dict(bank="menu", base=1854, kind="desc", lines=2),
    "blitz_desc": dict(bank="menu", base=1862, kind="desc", lines=2),
    "rare_item_desc": dict(bank="menu", base=1870, kind="desc", lines=2),
    "genju_attack_desc": dict(bank="menu", base=1892, kind="desc", lines=2, count=27),
    "genju_bonus_desc": dict(bank="menu", base=1481, kind="desc", lines=1),
    # the SNES list has 4 Fish slots (fresh .. rotten), the GBA one
    "rare_item_name": dict(bank="menu", base=1462, kind="name",
                           index=lambda k: k if k < 2 else 2 if k < 6 else k - 3,
                           short=gba_short_names.RARE_ITEM_NAME),
    "status_name": dict(bank="menu", base=1924, kind="name"),
    "genju_bonus_name": dict(bank="menu", base=1956, kind="name",
                             short=gba_short_names.GENJU_BONUS_NAME),
    "map_title": dict(base=5474, kind="title"),
})
# lists with FF6 Advance-exclusive entries that have GBA text (imported by default, new
# entries only). new_base: GBA index of the first new entry when the GBA keeps its new
# entries apart from the SNES-equivalent ones (menu bank 2648-2661: new spells/espers)
EXCLUSIVE = ["item_name", "item_desc", "magic_name", "magic_desc", "monster_name",
             "monster_special_name", "genju_attack_name", "genju_attack_desc",
             "map_title"]
LISTS["magic_desc"].update(new_base=2655, count=99)
# the GBA prefixes each esper attack description with its name ("Tidal Wave:{09D}..."),
# which the SNES descriptions don't; Gilgamesh's attack is "???" in the GBA menus, so its
# name stays the text_ex one (keep)
LISTS["genju_attack_desc"].update(new_base=2658, count=99, strip_name=True)
LISTS["genju_attack_name"].update(new_base=5392, count=99, keep={30},
                                  # 31-38: the name of each Advance esper attack (the
                                  # battle window; 27-30 are the menus' names)
                                  gba_index={31 + v: 5392 + v for v in range(8)})
# names: whole lists by default (GBA names everywhere)
NAMES = ["item_name", "magic_name", "monster_name", "monster_special_name", "genju_name",
         "genju_attack_name", "attack_name", "bushido_name", "dance_name", "battle_cmd_name",
         "char_name", "rare_item_name", "status_name", "genju_bonus_name", "map_title"]
for _n in NAMES:
    LISTS[_n]["whole"] = True
EXCLUSIVE += [n for n in NAMES if n not in EXCLUSIVE]
EXCLUSIVE.append("dlg")
# battle text: the whole GBA lists (S3 2026-12-05): battle event dialogue, attack and
# battle messages, monster AI dialogue (with the new monsters' in slots $8d-$9f)
for _n in ("battle_dlg", "attack_msg", "monster_dlg"):
    LISTS[_n]["whole"] = True
    EXCLUSIVE.append(_n)
# descriptions: the whole GBA lists (S4 2026-12-05), drawn in the GBA menu font
# (menu/big_text.asm, CopySmallLetterGfx) in lines of DESC_WIDTH pixels; the esper
# attack descriptions keep the attack's name in front, as the GBA shows them
DESC_LISTS = ("item_desc", "magic_desc", "lore_desc", "bushido_desc", "blitz_desc",
              "rare_item_desc", "genju_attack_desc", "genju_bonus_desc")
for _n in DESC_LISTS:
    LISTS[_n]["whole"] = True
    if _n not in EXCLUSIVE:
        EXCLUSIVE.append(_n)
del LISTS["genju_attack_desc"]["strip_name"]
NEW_ONLY = True
DESC_WIDTH = 224
MENU_CODES = {"09D": " ", "0A1": "``"}

# field dialogue window: text from x=4, the engine wraps words past x=224 and starts
# a new page (after a keypress) when its 4 lines are full
DLG_LINE = 220
# GBA wait/key timers take a number code {140}+n; SNES {wait:b}/{key:b} count b/4 s.
# Matching opera lines give SNES ~ 0.75 n for waits; timed keys are lengthened (the
# SNES intro lines use {key:24} where the GBA has n=12) since a keypress skips them.
DLG_WAIT = 0.75
DLG_KEY = 2.0
# GBA dialogue that explains GBA controls: keep the SNES text (SNES buttons)
DLG_GBA_CONTROLS = re.compile(r"\{24[5-9]\}|Button|\bSelect\b|\bStart\b| L | R |L and R|R and L")

# new (Advance-only) dialogue that names a GBA control: reworded for the SNES pad, the
# way the SNES text puts it (id: (GBA wording, SNES wording)). 3129: switching between
# the three parties is Select on the GBA, the Y button on the SNES
DLG_SNES_CONTROLS = {3129: ("Press Select", "Press the Y Button")}

# GBA dialogue changed for the SNES (approved by the user 2026-12-05), as short edits
# of the text extracted from the ROM (the script itself is never in this file).
# DLG_SNES_TEXT edits the GBA codes: tutorials and scenes naming GBA controls get the
# SNES buttons of the SNES text (Y switches parties, X opens the menu / goes
# amidships, Start shows the world map, Y holds the airship's heading; arrow icons in
# words; 610/612: L and R exist on the SNES, unchanged). The prologue screens (6-8)
# close on a timer, so each is condensed to one page of 4 lines of the SNES font.
_Y = [("Press Select", "Press the Y Button")]
DLG_SNES_TEXT = {
    6: [("at last receded, only{10E}{140}the charred ", "died, only the{10E}{140}"),
        ("the power of magic", "magic itself")],
    7: [("that followed", "since"), (" engines", ""), ("took the place of", "replaced"),
        (" slowly", "")],
    8: [("there now stands one who would{10E}{140}reawaken ", "now one would reawaken{10E}{140}"),
        (",{10E}{140}and use", ", and{10E}{140}use"),
        (" as a means{10E}{140}by which to ", " to{10E}{140}")],
    55: _Y, 878: _Y, 2615: _Y, 2963: _Y,
    607: [("Press Start", "Press the X Button")],
    610: [], 612: [],
    611: [("Press Select", "Press the X or Y Button")],
    613: [('{249} or {247} to select "',
           "left or right on the Control Pad to select{10E}{25F}")],
    616: [("{249}, then select a character and{10E}press",
           "left on the Control Pad, then select{10E}a character and press")],
    628: [("{246}, then select the esper{10E}with",
           "up on the Control Pad, then{10E}select the esper with")],
    934: [("{246} to go forward.{10E}Steer by pressing {249} or {247}. Press the{10E}B",
           "up on the Control{10E}Pad to go forward. Steer with left and{10E}right. Press the B")],
    1315: [("{249} or {247} to turn.{10E}Press {246} or {248} to adjust altitude.",
            "left or right on the Control Pad{10E}to turn. Press up or down to adjust"
            "{10E}altitude."),
           ("Press Start", "Press the X Button")],
    1318: [("Press Select", "Press Start"), ("{249} or the", "press left, or the"),
           ("{247} to make sharp,{10E}", "press right, to make{10E}sharp, "),
           ("both the L and R{10E}Buttons and use the {245}Control{10E}Pad",
            "the Y Button and use the{10E}Control Pad")],
}

# DLG_SNES_LAYOUT edits the converted SNES escapes of entries that don't fit the SNES
# window: choices can't wrap, so a long one continues on a line with {tab:3} like the
# SNES text; the three-way choices get the SNES layout; 1519 drops the sentence that
# repeats the question of the page before, so the choices fit their page
_T = "{n}{tab:3}"
DLG_SNES_LAYOUT = {
    362: [("{n}{choice} (Straight){n}", "{n}    {choice} (Straight){n}{n}"),
          ("          {choice} (Left)                  ", " {choice} (Left){tab:6}")],
    363: [("{n}          {choice} (Left)                  ", "{n}{n} {choice} (Left){tab:6}")],
    1319: [(" Continent.)", _T + "Continent.)")],
    1519: [("Shall I make a sword out of it?{n}", ""), (", ``", "," + _T + "``")],
    1756: [(" my party.", _T + "my party.")],
    1784: [(" your men?", _T + "your men?")],
    1790: [(" to ask.", _T + "to ask."), (" espers_", _T + "espers_")],
    1793: [(" them here{n}        in the ", _T + "them here in the" + _T)],
    1829: [(" spied or not.", _T + "spied or not.")],
}


def dlg_edit(text, edits, k):
    for old, new in edits:
        assert old in text, (k, old, text)
        text = text.replace(old, new)
    return text



DLG_MAX_X = 0xE0      # field text engine: new line when x + word width >= $e0 (x starts at 4)
DLG_FACE_X = 52       # x start on a page with the speaker's portrait (ex/face_ex.asm FACE_TEXT_X)
FACE_RE = re.compile(r"^\{face:\d+\}")
# Advance's portrait codes -> the port's portrait numbers (src/gfx/portrait_gfx.asm, and
# 19-22 in src/ex/face_ex.asm PortraitGfxEx; tools/gba_portraits.py)
FACE_CODES = {0x110 + i: i for i in range(14)}            # the playable characters
FACE_CODES.update({0x120: 16, 0x121: 17,                  # Leo, Banon
                   0x122: 19, 0x123: 20, 0x125: 21, 0x126: 22})  # Terra (esper), Kefka,
                                                          # Gestahl, Cid


def dlg_x0(page):
    """Text x start of a page: right of the portrait when it starts with {face:n}."""
    return DLG_FACE_X if FACE_RE.match(page) else 4


def dlg_lines(page):
    """Lines the field engine needs for a page (word-wraps like UpdateDlgTextOneLine)."""
    lines = 0
    space = line_width(" ")
    x0 = dlg_x0(page)
    for seg in page.split("{n}"):
        lines += 1
        x = x0
        for word in seg.split(" "):
            w = line_width(word)
            if x > x0 and x + w >= DLG_MAX_X:
                lines += 1
                x = x0
            x += w + space
    return lines


def dlg_balance_page(page):
    """Split a page that wraps past 4 lines with {page} at the sentence end (else comma)
    that balances the two parts, so the engine's auto page doesn't strand a word or two."""
    if dlg_lines(page) <= 4 or "{choice}" in page or "{tab:" in page:
        return page
    face = FACE_RE.match(page)
    face = face.group(0) if face else ""   # the second part keeps the portrait
    for pat in (r"(?<=[.!?_]) |(?<=[.!?_]'') ", r"(?<=,) ", r"(?<=[^ ]) (?=[^ {])"):
        best = None
        for m in re.finditer(pat, page):
            a, b = page[:m.start()], face + page[m.end():]
            la, lb = dlg_lines(a), dlg_lines(b.replace("{0}", ""))
            if la > 4:
                continue
            key = (max(la, min(lb, 4)), -la)
            if best is None or key < best[0]:
                best = (key, a, b)
        if best:
            return best[1] + "{page}" + dlg_balance_page(best[2])
    return page


def dlg_too_wide(line, x0=4):
    return x0 + line_width(line.replace("{0}", "").rstrip()) >= DLG_MAX_X


def dlg_join_page(page):
    """GBA line breaks are for its wider window: on a page with a line too wide for the
    SNES one, join the breaks that fall mid-sentence and let the engine word-wrap."""
    lines = page.split("{n}")
    x0 = dlg_x0(page)
    if not any(dlg_too_wide(ln, x0) for ln in lines):
        return page
    out = [lines[0]]
    for ln in lines[1:]:
        prev = out[-1]
        plain = not re.match(r" |\{tab:|\{choice\}", ln) and "{choice}" not in prev and "{tab:" not in prev
        if plain and prev and not re.search(r"[.!?_:)]('')?(\{[a-z:0-9]+\})*$", prev):
            out[-1] = prev.rstrip() + " " + ln.lstrip()
        else:
            out.append(ln)
    return "{n}".join(out)


SPEAKER_RE = re.compile(r"(\{[a-z]+\}|[A-Z][\w.' -]{0,18}):")


def dlg_face_ends(raw):
    """Pages of the raw Advance text that end with the portrait taken away: code {13F}
    (an answer by someone without a name follows, "Setzer, no!")."""
    return {i for i, p in enumerate(re.split(r"\{138\}|\{13E\}", raw)) if "{13F}" in p}


def dlg_carry_face(text, ends=()):
    """Advance marks the speaker's portrait only on the page where they start talking;
    its engine keeps the portrait on the pages that follow until someone else speaks or
    the text takes it away (ends: the last pages with it, dlg_face_ends).
    Give those pages the same {face:n} (the SNES engine drops it at a page without one),
    unless a page starts with another speaker or a choice line wouldn't fit beside it."""
    out, cur = [], None
    for i, p in enumerate(text.split("{page}")):
        if i - 1 in ends:
            cur = None
        m = FACE_RE.match(p)
        if m:
            cur = m.group(0)
        elif SPEAKER_RE.match(p):
            cur = None
        elif cur and p.replace("{0}", "").strip() and not any(
                "{choice}" in ln and dlg_too_wide(ln, DLG_FACE_X) for ln in p.split("{n}")):
            p = cur + p
        out.append(p)
    return "{page}".join(out)


def dlg_balance(text, ends=()):
    """Fix the layout of a converted dlg entry for the SNES window; raises DlgTooLong
    when a choice line doesn't fit (choices can't wrap)."""
    text = dlg_carry_face(text, ends)
    for page in text.split("{page}"):
        for ln in page.split("{n}"):
            if "{choice}" in ln and dlg_too_wide(ln, dlg_x0(page)):
                raise DlgTooLong(ln)
    return "{page}".join(dlg_balance_page(dlg_join_page(p)) for p in text.split("{page}"))


def dlg_convert(text, where):
    """GBA field dialogue -> SNES dlg escapes (soft line breaks left to the engine)."""
    toks = re.findall(r"\{[0-9A-F]{3}\}|.", text)
    centered = "{140}" in text
    out = []          # list of lines; each line a list of strings
    line = []
    lines = [line]
    quote_open = False
    i = 0

    def num(j):
        if j < len(toks) and re.fullmatch(r"\{[0-9A-F]{3}\}", toks[j]):
            v = int(toks[j][1:-1], 16) - 0x140
            if 0 <= v < 0x200:
                return v
        raise ValueError(f"{where}: timer code without a number in {text!r}")

    def newline(hard):
        nonlocal line
        line = []
        lines.append(line)
        if hard:
            lines[-2].append("{n}")
        else:
            lines[-2].append("{soft}")

    while i < len(toks):
        t = toks[i]
        i += 1
        if not t.startswith("{"):
            if t == '"':
                prev = "".join(line)[-1:]
                if quote_open or (prev and prev not in " ({}"):
                    line.append("''")
                    quote_open = False
                else:
                    line.append("``")
                    quote_open = True
            else:
                line.append("*" if t == "*" else ASCII_FIX.get(t, t))
            continue
        c = int(t[1:-1], 16)
        if c == 0x10E:
            newline(False)
        elif c == 0x10F:
            break
        elif c in FACE_CODES and not "".join(line) and (len(lines) == 1 or "{page}" in "".join(lines[-2])):
            line.append("{face:%d}" % FACE_CODES[c])   # the speaker's portrait (a new page)
        elif 0x110 <= c <= 0x126 or c in (0x137, 0x13F, 0x142, 0x143):
            pass  # other speaker tags, window/style codes: no SNES equivalent needed
        elif 0x127 <= c <= 0x134:
            line.append("{%s}" % CHAR_NAMES[c - 0x127])
        elif c == 0x135:
            line.append("{wait}")
        elif c == 0x136:
            n = num(i)
            i += 1
            if n >= 0x100:      # {243}: end of a prologue screen (SNES: long wait + key)
                line.append("{wait:255}{key}")
            else:
                line.append("{wait:%d}" % max(1, min(255, round(n * DLG_WAIT))))
        elif c == 0x13A:
            line.append("{key:%d}{key}" % max(1, min(255, round(num(i) * DLG_KEY))))
            i += 1
        elif c in (0x138, 0x13E):
            line.append("{page}")
            line = []
            lines.append(line)
            if i < len(toks) and toks[i] == "{10E}":
                i += 1
        elif c == 0x139:
            line.append("{choice}")
        elif c == 0x13B:
            line.append("{gp}")
        elif c == 0x13C:
            line.append("{item}")
        elif c == 0x13D:
            line.append("{spell}")
        elif c == 0x140:
            line.append("{center}")
        elif c == 0x244:
            line.append("--")
        elif c == 0x25E:
            line.append("'")
        elif c == 0x25F:
            line.append("``")
            quote_open = True
        elif c == 0x260:
            line.append("{note}")
        elif c == 0x06F:
            line.append("n")
        else:
            raise ValueError(f"{where}: no SNES equivalent for {t} in {text!r}")

    # join lines: GBA soft breaks become spaces unless the next line is a new speaker,
    # a choice, indented, centered, or follows a pause
    out = ""
    for k, ln in enumerate(lines):
        s = "".join(ln)
        if s.endswith("{soft}"):
            body = s[:-6]
            nxt = "".join(lines[k + 1]) if k + 1 < len(lines) else ""
            hard = (centered or not body or not nxt or nxt.startswith((" ", "{choice}"))
                    or re.match(r"(\{face:\d+\})?(\{[a-z]+\}|[A-Z][\w.' -]{0,18}):", nxt)
                    or re.search(r"(\{key\}|\{wait(:\d+)?\})$", body))
            s = body + ("{n}" if hard else " ")
        out += s
    out = out.replace("...", "_")
    out = re.sub(r" +(\{n\}|\{page\})", r"\1", out)
    out = dlg_center(out, where) if centered else out.replace("{center}", "")
    # a line indented with spaces for the GBA's wider window: drop leading spaces until it
    # fits the SNES window (else the engine wraps it, leaving a line of spaces)
    def fit_indent(m):
        seg = m.group(0)
        # (room for the space added before a pause below)
        while seg.startswith(" ") and "{choice}" not in seg and dlg_lines(
                re.sub(r"([^ }])(\{wait:\d+\})", r"\1 \2", seg)) > 1:
            seg = seg[1:]
        return seg
    out = re.sub(r"(?:(?<=\{n\})|(?<=\{page\})|^) +[^{]*(?:\{(?!n\}|page\})[^}]*\}[^{]*)*", fit_indent, out)
    # a pause right after a letter: the SNES engine copies a letter's tile to vram only
    # when the next one is drawn, so the last letters before the pause stay hidden (as
    # "ar" of "in your ear{wait:22}"); the SNES script always has a space there
    # (not on a page where the space would push a line past the window)
    pages = []
    tabs = lambda s: re.sub(r"\{tab:(\d+)\}", lambda m: " " * int(m.group(1)), s)
    for page in out.split("{page}"):
        # (the space moves before the pause: with Advance's own after it there were two)
        spaced = re.sub(r"([^ }]|\{note\})(\{wait:\d+\}) ?", r"\1 \2", page)
        pages.append(spaced if dlg_lines(tabs(spaced)) == dlg_lines(tabs(page)) else page)
    out = "{page}".join(pages)
    # a timed pause that ends a page or the text continues by itself on the GBA; the
    # SNES engine needs {key} (key timer of 1 frame) after it, as in the SNES script
    # (a bare {wait:n} there waits for the player: cutscene lines would stall)
    return re.sub(r"(\{wait:\d+\})(?=\{page\}|$)", r"\1{key}", out) + "{0}"


class DlgTooLong(Exception):
    pass


def timed_cuts(lines):
    """Page cuts for timed text: pages of at most 4 lines, each cut after a line that ends
    in a {wait} (optionally {key}); the latest such cuts, so closing choices stay together.
    None if there is no such split."""
    n = len(lines)
    timed = [bool(re.search(r"\{wait:\d+\}(\{key\})?$", ln)) for ln in lines]
    best = {0: [0]}                      # best[i]: cuts for lines[:i] (i is a cut point)
    for i in range(1, n + 1):
        if i < n and not timed[i - 1]:
            continue
        cand = [j for j in range(max(0, i - 4), i) if j in best]
        if cand:
            j = min(cand, key=lambda j: (len(best[j]), -j))   # fewest pages, latest cut
            best[i] = best[j] + [i]
    return best.get(n) if n > 4 else None


def dlg_center(text, where):
    """Centered GBA text (prologue, opera): lines wider than the SNES window are
    re-wrapped per page, each line is centered with a {tab:n}. More than 4 lines on a
    page raises DlgTooLong (the caller keeps the SNES entry)."""
    width = DLG_LINE - 8

    def centered(p):
        body = re.sub(r"(\{(?:wait|key)[^}]*\})+$", "", p)
        # centered with the characters' own names, as Advance does (line_width counts
        # the widest name possible: that one must still fit)
        named = re.sub(r"\{(%s)\}" % "|".join(CHAR_NAMES), lambda m: m.group(1).title(), body)
        pad = (DLG_LINE - line_width(named)) // 2 // SPACE_WIDTH
        pad = min(pad, (DLG_LINE - line_width(body)) // SPACE_WIDTH)
        return ("{tab:%d}" % pad if pad > 0 else "") + p

    pages = []
    for page in text.split("{page}"):
        out, raw = [], []
        for ln in page.split("{n}"):
            if "{center}" not in ln:
                out.append(ln)               # e.g. choices: left as they are
                raw = None
                continue
            ln = ln.replace("{center}", "").strip()
            if raw is not None:
                raw.append(ln)
            pieces = [ln] if line_width(ln) <= width else split_balanced(ln, width)
            out.extend(centered(p) for p in pieces)
        # the GBA breaks its centered lines short (opera, prologue): a page of more than 4
        # SNES lines is re-wrapped as one text, which usually fits 4 balanced lines; an
        # extra page would wait for a key in the middle of a scene timed to the music
        if len(out) > 4 and raw:
            pieces = split_balanced(" ".join(raw), width)
            if len(pieces) <= 4:
                out = [centered(p) for p in pieces]
        if len(out) > 4 and "{wait:255}" in page:
            raise DlgTooLong(where)  # auto-advancing prologue screen: one page only
        cuts = timed_cuts(out) if "{wait:" in page else None
        if cuts:
            # timed text (opera arias): cut only after a line that ends in a {wait}, and
            # end it with {key} as the SNES script does ({wait}{key}{page} turns the page
            # by itself; a bare {page} waits for a button and stalls the scene)
            for c in cuts[1:-1]:
                if not out[c - 1].endswith("{key}"):
                    out[c - 1] += "{key}"
        else:
            # more than 4 lines: continue on another page (the player presses a key); the
            # pages are cut from the end so closing choices stay on one page
            first = len(out) % 4 or 4
            cuts = [0] + list(range(first, len(out), 4)) + [len(out)]
            waits = re.findall(r"\{wait:\d+\}", page)
            if waits:
                # timed text without a {wait} to cut at: the cut gets the page's closing
                # wait, so it turns by itself like the rest of the scene
                for c in cuts[1:-1]:
                    out[c - 1] += waits[-1] + "{key}"
        pages.extend("{n}".join(out[a:b]) for a, b in zip(cuts, cuts[1:]))
    return "{page}".join(pages)


SPACE_WIDTH = max(1, line_width(" "))


def fixed_name(g, offset, size, i):
    """Name i of a fixed-length GBA table in the SNES-like encoding; None if empty or
    a placeholder."""
    out = ""
    for c in g[offset + size * i:offset + size * (i + 1)]:
        if 0x20 <= c < 0x3A:
            out += chr(c - 0x20 + ord("A"))
        elif 0x3A <= c < 0x54:
            out += chr(c - 0x3A + ord("a"))
        elif 0x54 <= c < 0x5E:
            out += chr(c - 0x54 + ord("0"))
        elif c == 0xFF:
            out += " "
        else:
            return None
    return out.rstrip() or None

# top message window: 28 tiles of large-font text, one line shown at a time, so a
# {wait} goes before each new line break (it scrolls away after the wait)
MSG_WIDTH = 224
# bottom dialogue window (battle events): text from x=24, clipped at x=232 (a line
# measuring 210 shows whole, 218 is cut); it shows several lines, so no {wait}
DLG_WIDTH = 210

CHAR_NAMES = ["terra", "locke", "cyan", "shadow", "edgar", "sabin", "celes", "strago",
              "relm", "setzer", "mog", "gau", "gogo", "umaro"]

# GBA codes (decoded as {XXX}) -> SNES text, for battle messages
MSG_CODES = {
    "10E": "{n}", "136": "{wait}", "13A": "{key}", "14B": "{key}",
    "13E": "", "10F": "",
    "154": "{var0}", "155": "{var1}",
    "244": "--", "25E": "'", "06F": "n",
    "245": "", "246": "Up", "247": "Right", "248": "Down", "249": "Left",
}
MSG_VARS = {"144": "{var_char}", "145": "{var_item}", "146": "{var_attack}"}
for _i, _n in enumerate(CHAR_NAMES):
    MSG_CODES[f"{0x127 + _i:03X}"] = "{%s}" % _n

# {053}: a special letter only used at the end of "Ipooh" (dropped, the SNES name)
NAME_CODES = {"06F": "n", "25E": "'", "053": ""}

# ASCII the SNES large/small fonts lack -> replacement
ASCII_FIX = {"&": "and", "*": "", "[": "(", "]": ")"}


def convert(text, kind, where):
    out = []
    toks = re.findall(r"\{[0-9A-F]{3}\}|.", text)
    i = 0
    quote_open = False
    while i < len(toks):
        t = toks[i]
        i += 1
        if t.startswith("{"):
            code = t[1:-1]
            if kind == "msg" and code == "156" and i < len(toks) and toks[i][1:-1] in MSG_VARS:
                out.append(MSG_VARS[toks[i][1:-1]])
                i += 1
            elif code == "25F":
                out.append("``")
                quote_open = True
            elif kind == "msg" and code in MSG_CODES:
                out.append(MSG_CODES[code])
            elif kind == "name" and code in NAME_CODES:
                out.append(NAME_CODES[code])
            else:
                raise ValueError(f"{where}: no SNES equivalent for {t} in {text!r}")
        elif t == '"':
            prev = out[-1][-1:] if out else ""
            if quote_open or (prev and prev not in " ({}"):
                out.append("''")
                quote_open = False
            else:
                out.append("``")
                quote_open = True
        else:
            out.append("*" if t == "*" and kind == "msg" else ASCII_FIX.get(t, t))
    if kind == "msg":
        return "".join(out).replace("...", "_")     # the SNES font's ellipsis
    return "".join(out)


def reflow(text):
    """Turn soft line breaks into spaces: a {n} is kept only after a pause ({key}/{wait})
    or a speaker label ("Wedge:"), the GBA's other breaks were made for its wider window."""
    parts = text.split("{n}")
    out = parts[0]
    for p in parts[1:]:
        if re.search(r"(\{key\}|\{wait\}|:)$", out) or out.endswith("{n}") or not out:
            out += "{n}" + p
        else:
            out += " " + p
    return out


def split_balanced(line, width, line_width=line_width):
    """Split at spaces into the fewest lines <= width, with the widest one as narrow as
    possible (so "a long sentence" does not leave a single word on its last line)."""
    words = line.split(" ")
    n = len(words)
    # best[i] = (lines, widest, pieces) for words[i:]
    best = [None] * n + [(0, 0, [])]
    for i in range(n - 1, -1, -1):
        for j in range(i + 1, n + 1):
            piece = " ".join(words[i:j])
            w = line_width(piece)
            if w > width and j > i + 1:
                break
            rest = best[j]
            cand = (rest[0] + 1, max(w, rest[1]), [piece] + rest[2])
            if best[i] is None or cand[:2] < best[i][:2]:
                best[i] = cand
    return best[0][2]


def wrap(text, width, pause):
    """Re-wrap each {n}-separated line to at most <width> pixels, breaking at spaces;
    <pause> is put before each new break (the battle window shows one line at a time)."""
    lines = []
    for line in reflow(text).split("{n}"):
        if line_width(line) <= width:
            lines.append(line)
            continue
        pieces = split_balanced(line, width)
        lines.extend(p + pause for p in pieces[:-1])
        lines.append(pieces[-1])
    return "{n}".join(lines)


def snes_list(name):
    """Merged SNES list as (header lines, [(label line, text)])."""
    files = [os.path.join(ROOT, "assets", "text", f"{name}.en.txt")]
    ex = os.path.join(ROOT, "assets", "text_ex", f"{name}.en.txt")
    if os.path.exists(ex):
        files.append(ex)
    merged = subprocess.run([sys.executable, os.path.join(HERE, "merge_text_ex.py")] + files,
                            check=True, capture_output=True).stdout.decode("utf-8")
    header, entries, cur = [], [], None
    for line in merged.split("\n"):
        if line.startswith("#text"):
            cur = [line, []]
            entries.append(cur)
        elif cur is None:
            header.append(line)
        elif line and not line.startswith("#"):
            cur[1].append(line)
    return header, [(lbl, "".join(t)) for lbl, t in entries]


_DESC_FONT = []


def desc_width(text):
    """Pixel width of description text in the GBA menu font (the description lists'
    codes; the open quote is drawn as the close one, menu/big_text.asm)."""
    if not _DESC_FONT:
        sys.path.insert(0, os.path.join(HERE, "romtools"))
        import romtools as rt
        font = os.path.join(ROOT, "assets", "data", "vwf", "menu_font.bin")
        if not os.path.exists(font):
            raise SystemExit("run tools/gba_menu_font.py first (assets/data/vwf/menu_font.bin)")
        codec = rt.TextCodec()
        for t in ("big_symbols_en", "null_terminated_en", "text_en"):
            codec.load_char_table(os.path.join(HERE, "char_table", t + ".json"))
        _DESC_FONT.extend([codec, open(font, "rb").read()])
    codec, font = _DESC_FONT
    w = 0
    for c in codec.encode(text):
        c = 0xC2 if c == 0xD3 else c
        g = font[(c - 0x80) * 17] if c >= 0x80 else 0
        assert g, f"no GBA menu font glyph for {c:#x} in {text!r}"
        w += g
    return w


def desc_convert(raw, lines, where):
    """Menu-bank description -> SNES desc text in <lines> lines; None if it doesn't fit.
    The GBA line breaks ({09D}) are kept where its lines fit (they leave room for the MP
    cost on the second line, and put a blitz's or esper attack's name on a line of its
    own); otherwise the text is re-wrapped."""
    def clean(t):
        t = re.sub(r"\{([0-9A-F]{3})\}", lambda m: MENU_CODES[m.group(1)], t)
        t = re.sub(r" +", " ", "".join(ASCII_FIX.get(c, c) for c in t)).strip()
        return re.sub(r'"', "''", t)
    pieces = [p for p in (clean(t) for t in raw.split("{09D}")) if p]
    if len(pieces) > lines or any(desc_width(p) > DESC_WIDTH for p in pieces):
        text = " ".join(pieces)
        pieces = [text] if desc_width(text) <= DESC_WIDTH else split_balanced(text, DESC_WIDTH,
                                                                              desc_width)
    if len(pieces) > lines or any(desc_width(p) > DESC_WIDTH for p in pieces):
        return None
    return "{n}".join(pieces) + "{0}"


# names shortened for the SNES fields: (list header, short, full); the field menus
# draw the full name (menu/vwf.asm, VwfLongName) where it fits
LONG_PAIRS = []
# not drawn by the field menus
LONG_SKIP = {"map_title", "char_name"}       # monster specials: the battle window
LONG_BUCKETS = 64
# names of the FF6 Advance additions (assets/text_ex) shortened for the SNES field
# by hand: (short, GBA name)
EX_LONG_NAMES = {"genju_name": [("Leviathn", "Leviathan"), ("Gilgamsh", "Gilgamesh")]}
# battle menu labels kept short in the SNES text, full in the GBA's wording
# (btlgfx/menu_data.asm; SNES menu codes): the def. window says "Defend"
RAW_LONG_PAIRS = [(bytes([0x83, 0x9e, 0x9f, 0xc5]),                      # Def.
                   bytes([0x83, 0x9e, 0x9f, 0x9e, 0xa7, 0x9d]))]         # Defend


def vwf_fingerprint(code):
    # as VwfString: fp = fp * 33 + character
    fp = 0
    for c in code:
        fp = (fp * 33 + c) & 0xFFFF
    return fp


def write_long_names():
    sys.path.insert(0, os.path.join(HERE, "romtools"))
    import romtools as rt
    font = os.path.join(ROOT, "assets", "data", "vwf", "menu_font.bin")
    if not os.path.exists(font):
        raise SystemExit("run tools/gba_menu_font.py first (assets/data/vwf/menu_font.bin)")
    font = open(font, "rb").read()

    def width(code):
        if code < 0x80:
            return 8
        w = font[(code - 0x80) * 17]
        return w if w else 8

    codecs = {}
    entries = {}
    for header, short, full in LONG_PAIRS:
        key = tuple(h for h in header if h.startswith("#char_tbl"))
        if key not in codecs:
            c = rt.TextCodec()
            for h in key:
                c.load_char_table(os.path.join(HERE, "char_table", h.split(":")[1] + ".json"))
            codecs[key] = c
        # the menus draw the space inside names ($fe) as $ff (VwfDrawPos_ext) and
        # skip blank cells around a piece: {pad} isn't part of it
        sc = bytes(codecs[key].encode(short)).replace(b"\xfe", b"\xff").strip(b"\xff")
        fc = bytes(codecs[key].encode(full)).replace(b"\xfe", b"\xff").strip(b"\xff")
        if sc in entries and entries[sc] != fc:
            entries[sc] = None           # the same short name for two names: keep it short
            continue
        entries.setdefault(sc, fc)
    for sc, fc in RAW_LONG_PAIRS:
        entries.setdefault(sc, fc)
    buckets = [[] for _ in range(LONG_BUCKETS)]
    for sc, fc in entries.items():
        if fc is not None:
            assert len(fc) <= 30 and len(sc) < 64, (sc, fc)
            buckets[vwf_fingerprint(sc) % LONG_BUCKETS].append((sc, fc))
    # 64 bucket heads, then entries: next, fingerprint, short length, short,
    # full length, full width (pixels), full
    out = bytearray(LONG_BUCKETS * 2)
    n = 0
    for b, chain in enumerate(buckets):
        prev = None
        for sc, fc in sorted(chain):          # sorted: the same table whatever the import order
            ofs = len(out)
            if prev is None:
                out[b * 2:b * 2 + 2] = ofs.to_bytes(2, "little")
            else:
                out[prev:prev + 2] = ofs.to_bytes(2, "little")
            px = sum(width(c) for c in fc)
            out += bytes(2) + vwf_fingerprint(sc).to_bytes(2, "little")
            out += bytes([len(sc)]) + sc + bytes([len(fc), min(px, 255)]) + fc
            prev = ofs
            n += 1
    dst = os.path.join(ROOT, "assets", "data", "vwf", "long_names.bin")
    open(dst, "wb").write(out)
    print(f"{dst}: {n} full names, {len(out)} bytes")


def import_list(g, banks, name, write=True):
    cfg = LISTS[name]
    dec, ptrs, end = banks[cfg.get("bank", "main")]
    header, entries = snes_list(name)
    if "item_size" in cfg:
        header = [f"#item_size:{cfg['item_size']}" if h.startswith("#item_size") else h for h in header]
    out = header[:]
    if out and out[-1] != "":
        out.append("")
    # entries before the text_ex additions exist in the SNES game: keep them (NEW_ONLY)
    ex = os.path.join(ROOT, "assets", "text_ex", f"{name}.en.txt")
    n_new = open(ex).read().count("#text") if os.path.exists(ex) else 0
    first_new = len(entries) - n_new if NEW_ONLY and not cfg.get("whole") else 0
    long_lines = 0
    item_size = int(next((h.split(":")[1] for h in header if h.startswith("#item_size")), 0))
    too_long = []
    for k, (label, old) in enumerate(entries):
        if k in cfg.get("fixed_ids", {}):
            new = fixed_name(g, *cfg["fixed_ids"][k])
            assert new, (name, k)
            out.extend([label, cfg.get("short", {}).get(new, new), ""])
            continue
        if (k < first_new and k not in cfg.get("new_ids", ())) or k in cfg.get("keep", ())                 or k >= cfg.get("count", len(entries)):
            out.extend([label, old, ""])  # no GBA string for this entry: keep it
            continue
        if cfg["kind"] == "dlg" and k in DLG_SNES_LAYOUT:
            new = dlg_edit(dlg_convert(gba_text.decode(g, ptrs[k], dec), f"dlg[{k}]"),
                           DLG_SNES_LAYOUT[k], k)
            for ln in re.split(r"\{n\}|\{page\}", new):
                # choices and their {tab} continuations can't wrap
                assert not (("{choice}" in ln or ln.startswith("{tab:")) and dlg_too_wide(ln)), (k, ln)
            assert all(dlg_lines(p) <= 4 for p in new.split("{page}")), k
            out.extend([label, new, ""])
            continue
        if cfg["kind"] == "dlg":
            raw = dlg_edit(gba_text.decode(g, ptrs[k], dec), DLG_SNES_TEXT.get(k, ()), k)
            remap = DLG_SNES_CONTROLS.get(k)
            if remap:
                assert remap[0] in raw, (k, raw)
                raw = raw.replace(*remap)
            controls = not remap and k not in DLG_SNES_TEXT and DLG_GBA_CONTROLS.search(raw)
            if k == 0 or raw.strip() in ("", "{10F}") or controls:
                new = old            # unused, font test or GBA controls: keep SNES
                if controls and k >= first_new:
                    print(f"kept placeholder: dlg[{k}] names GBA controls, "
                          "add it to DLG_SNES_CONTROLS")
            else:
                try:
                    new = dlg_balance(dlg_convert(raw, f"dlg[{k}]"), dlg_face_ends(raw))
                except ValueError as e:
                    if NEW_ONLY and not isinstance(e, DlgTooLong):
                        print(f"kept placeholder: {e}")
                        new = old
                    else:
                        new = old    # centered page needs > 4 lines: keep SNES
                        too_long.append(f"{k}")
                    out.extend([label, new, ""])
                    continue
                except DlgTooLong:
                    new = old        # centered page needs > 4 lines: keep SNES
                    too_long.append(f"{k}")
            out.extend([label, new, ""])
            continue
        if cfg["kind"] == "fixed":
            new = fixed_name(g, cfg["offset"], cfg["size"], cfg["index"](k)) or old
            out.extend([label, new, ""])
            continue
        if k in cfg.get("gba_index", {}):
            gi = cfg["gba_index"][k]
        elif "new_base" in cfg and k >= len(entries) - n_new:
            gi = cfg["new_base"] + k - (len(entries) - n_new)
        else:
            gi = cfg["base"] + cfg.get("index", lambda k: k)(k)
        raw = gba_text.decode(g, ptrs[gi], dec, end)
        if cfg.get("strip_name") and re.match(r"[^{]{1,20}:[{]09D[}]", raw):
            raw = raw.split("{09D}", 1)[1]
        if cfg["kind"] == "desc":
            new = desc_convert(raw, cfg["lines"], f"{name}[{k}]") if raw.strip() else old
            if new is None and re.match(r"[^:{]{1,20}:[{]09D[}]", raw):
                # "Aura Cannon:{09D}Blasts..." -> drop the name the SNES list already shows
                new = desc_convert(raw.split("{09D}", 1)[1], cfg["lines"], f"{name}[{k}]")
            if new is None:
                new = old            # too long for the SNES window: keep SNES
                too_long.append(f"{k}")
            out.append(label)
            out.extend(re.sub(r"(\{n\})", r"\1\n", new).split("\n"))
            out.append("")
            continue
        if cfg["kind"] == "title":
            new = convert(raw, "msg", f"{name}[{k}]")
            # SNES map titles are all caps
            new = new.upper() + "{0}" if new else old
            out.extend([label, new, ""])
            continue
        if cfg["kind"] == "msg":
            width, pause = MSG_WIDTH, "{wait}"
            if cfg.get("window") == "bottom" and label[6:] not in cfg["top"]:
                width, pause = DLG_WIDTH, ""
            if raw.strip() in ("", "{10F}"):
                new = old            # GBA slot unused: keep the SNES entry
            else:
                new = wrap(convert(raw, "msg", f"{name}[{k}]"), width, pause)
                if not new.endswith("{0}"):
                    new += "{0}"
                long_lines += sum(1 for ln in new.split("{n}") if line_width(ln) > width)
        else:
            # SNES names may start with an icon ({black}, {dagger}...): keep it
            icon = re.match(r"\{[a-z_]+\}", old)
            icon = icon.group(0) if icon else ""
            new = convert(raw, "name", f"{name}[{k}]")
            full = new
            new = cfg.get("short", {}).get(new, new)
            if new and new != full and cfg.get("whole") and name not in LONG_SKIP:
                LONG_PAIRS.append((header, icon + new, icon + full))
            if not new:
                new = old            # GBA slot unused: keep the SNES entry
            else:
                if len(new) > item_size - len(icon and "x"):
                    too_long.append(f"{k}:{new}")
                new = icon + new
        out.append(label)
        # one {n}-separated line per text line, like the SNES files
        out.extend(re.sub(r"(\{n\})", r"\1\n", new).split("\n") if cfg["kind"] == "msg" else [new])
        out.append("")
    for short, full in EX_LONG_NAMES.get(name, ()):
        LONG_PAIRS.append((header, short, full))
    if too_long and cfg["kind"] == "desc":
        print(f"{name}: kept SNES text (GBA text needs more than {cfg['lines']} line(s)): "
              + " ".join(too_long))
    elif too_long and cfg["kind"] == "dlg":
        print(f"{name}: kept SNES text (centered page over 4 lines or choice too wide): "
              + " ".join(too_long))
    elif too_long:
        raise ValueError(f"{name}: longer than {item_size} (add to gba_short_names): "
                         + " | ".join(too_long))
    if not write:
        return
    dst = os.path.join(ROOT, "assets", "text_gba", f"{name}.en.txt")
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    open(dst, "w", encoding="utf-8").write("\n".join(out))
    note = f", {long_lines} lines still too wide" if long_lines else ""
    print(f"{dst}: {len(entries)} entries{note}")


# field menu labels in the GBA wording, currency Gil (user, 2026-12-04): src/menu/menu_text.en.inc
# string -> GBA menu bank string (a tuple: joined with double spaces, which keep
# the 8x8 columns), and the cells the label may cover up to the next thing drawn
# (0: no limit, not a positioned string). menu/vwf.asm draws it in the GBA font.
# A label wider than its cells keeps the SNES text (printed).
MENU_LABELS = [
    # main menu
    ("MAIN_MENU_ITEM", 1, 7), ("MAIN_MENU_FORMATION", 40, 8), ("MAIN_MENU_ORDER", 40, 6), ("MAIN_MENU_SKILLS", 2, 7), ("MAIN_MENU_RELIC", 4, 7),
    ("MAIN_MENU_GIL", 11, 4), ("BESTIARY_GP", 11, 0),
    # skills
    ("SKILLS_LIST_BUSHIDO", 50, 7), ("SKILLS_BUSHIDO_TITLE", 50, 6),
    ("SKILLS_MP_COST", 63, 5), ("SKILLS_MP_NEEDED", 63, 6), ("SKILLS_MAGIC_TITLE", 49, 6),
    ("GENJU_AT_LEVEL_UP", (55, " "), 0),       # the bonus follows
    ("GENJU_LEARN_RATE", 230, 10), ("GENJU_LEARN_PCT", 231, 6),
    # items
    ("ITEM_TITLE", 1, 5), ("ITEM_OPTION_USE", 45, 5), ("ITEM_OPTION_ARRANGE", 46, 5),
    ("ITEM_OPTION_RARE", 47, 4),
    # item target select (the A/B buttons are sprites: menu/button_gba.asm)
    ("ITEM_OWNED", 235, 7), ("ITEM_TARGET_TITLE", 229, 9),
    ("ITEM_TARGET_CONFIRM", 213, 7), ("ITEM_TARGET_BACK", 225, 7),
    ("ITEM_STRENGTH", 56, 8), ("ITEM_SPEED", 57, 8), ("ITEM_STAMINA", 58, 8),
    ("ITEM_MAG_PWR", 59, 8), ("ITEM_ATTACK_PWR", 79, 8), ("ITEM_DEFENSE", 80, 8),
    ("ITEM_EVADE", 81, 8), ("ITEM_MAG_DEF", 82, 8), ("ITEM_MAG_EVADE", 83, 8),
    ("ITEM_ELEMENT_HALF", 257, 14), ("ITEM_ELEMENT_ABSORB", 258, 14),
    ("ITEM_ELEMENT_NULL", 259, 14), ("ITEM_ELEMENT_WEAK", 260, 14),
    ("ITEM_BUSHIDO", 50, 11), ("ITEM_RUNIC", 357, 11), ("ITEM_2HAND", 254, 11),
    # equip, relic
    ("EQUIP_RHAND", 75, 7), ("EQUIP_LHAND", 76, 7), ("EQUIP_HEAD", 77, 7),
    ("EQUIP_BODY", 78, 7), ("EQUIP_RELIC1", 276, 7), ("EQUIP_RELIC2", 276, 7),
    ("EQUIP_TITLE_EQUIP", 3, 5), ("EQUIP_TITLE_REMOVE", 73, 5), ("RELIC_TITLE", 4, 5),
    ("EQUIP_OPTION_EQUIP", 3, 7), ("EQUIP_OPTION_OPTIMUM", 72, 9),
    ("EQUIP_OPTION_REMOVE", 73, 7), ("EQUIP_OPTION_EMPTY", 74, 6),
    ("RELIC_OPTION_EQUIP", 3, 7), ("RELIC_OPTION_REMOVE", 73, 7),
    ("EQUIP_STRENGTH", 56, 8), ("EQUIP_SPEED", 57, 8), ("EQUIP_STAMINA", 58, 8),
    ("EQUIP_MAG_PWR", 59, 8), ("EQUIP_ATTACK_PWR", 79, 8), ("EQUIP_DEFENSE", 80, 8),
    ("EQUIP_EVADE", 81, 8), ("EQUIP_MAG_DEF", 82, 8), ("EQUIP_MAG_EVADE", 83, 8),
    # status
    ("STATUS_STRENGTH", 56, 10), ("STATUS_SPEED", 57, 10), ("STATUS_STAMINA", 58, 10),
    ("STATUS_MAG_PWR", 59, 10), ("STATUS_ATTACK_PWR", 79, 10), ("STATUS_DEFENSE", 80, 10),
    ("STATUS_EVADE", 81, 10), ("STATUS_MAG_DEF", 82, 10), ("STATUS_MAG_EVADE", 83, 10),
    ("STATUS_YOUR_EXP", 84, 12), ("STATUS_LEVEL_UP_EXP", 85, 12),
    ("STATUS_TITLE", 5, 6), ("STATUS_CMDS", 209, 9),
    ("STATUS_SET_CMDS", ("Select ", 212), 12),
    ("STATUS_NEXT", 210, 4), ("STATUS_NEXT2", 210, 4),
    ("STATUS_EQ_RHAND", 75, 7), ("STATUS_EQ_LHAND", 76, 7), ("STATUS_EQ_HEAD", 77, 7),
    ("STATUS_EQ_BODY", 78, 7), ("STATUS_EQ_RELIC1", 276, 7), ("STATUS_EQ_RELIC2", 276, 7),
    ("STATUS_EQ_ESPER", 211, 7),
    # save / load
    ("FILE_SAVE_TITLE", 176, 8), ("FILE_LOAD_TITLE", 177, 8), ("FILE_LABEL", 174, 4), ("FILE_LABEL_TOP", 174, 4),
    ("FILE_CONFIRM_A", 213, 7), ("FILE_BACK_B", 225, 7),
    ("FILE_SAVE_MSG_1", ("line", 159, 0), 9), ("FILE_SAVE_MSG_2", ("line", 159, 1), 9),
    ("FILE_LOAD_MSG", 167, 9), ("FILE_YES", 32, 4), ("FILE_NO", 33, 4), ("FILE_EMPTY", 262, 8),
    # shop
    ("SHOP_OPTIONS_TEXT", (232, 233, 234), 0),
    ("SHOP_OWNED", 235, 7), ("SHOP_EQUIPPED", 236, 7),
    ("SHOP_GIL_1", 11, 3), ("SHOP_GIL_2", 11, 3), ("SHOP_GIL_3", 11, 3),
    ("SHOP_POWER", 79, 11), ("SHOP_DEFENSE", 80, 11),
    ("SHOP_TYPE_1", 967, 7), ("SHOP_TYPE_2", 968, 7), ("SHOP_TYPE_3", 971, 7), ("SHOP_TYPE_4", 970, 7),
    ("SHOP_OPT_BUY", 232, 5), ("SHOP_OPT_SELL", 233, 5), ("SHOP_OPT_EXIT", 234, 5),
    ("SHOP_HINT_UP", 237, 7), ("SHOP_HINT_DOWN", 238, 7), ("SHOP_HINT_RIGHT", 239, 8), ("SHOP_HINT_LEFT", 240, 8),
    ("SHOP_GREETING_MSG", 149, 19), ("SHOP_BUY_MSG", 150, 19),
    ("SHOP_BUY_QTY_MSG", 151, 19), ("SHOP_SELL_MSG", 274, 19),
    ("SHOP_SELL_QTY_MSG", 153, 19), ("SHOP_BYE_MSG", 154, 19),
    ("SHOP_NOT_ENOUGH_GIL_MSG", 156, 19), ("SHOP_TOO_MANY_MSG", 155, 19),
    ("SHOP_ONLY_ONE_MSG", 152, 19),
    # config
    ("CONFIG_BATTLE_MODE", 86, 10), ("CONFIG_BATTLE_SPEED", 89, 10),
    ("CONFIG_MSG_SPEED", 215, 10), ("CONFIG_CMD_SET", 101, 10), ("CONFIG_GAUGE", 104, 10),
    ("CONFIG_CURSOR", 110, 10), ("CONFIG_REEQUIP", 113, 10), ("CONFIG_MAGIC_ORDER", 221, 10),
    ("CONFIG_WINDOW_LABEL", 269, 10), ("CONFIG_COLOR", 270, 10), ("CONFIG_WINDOW_COLORS", 271, 10),
    ("CONFIG_ACTIVE", 87, 8), ("CONFIG_WAIT", 88, 8), ("CONFIG_CMD_WINDOW", 102, 8),
    ("CONFIG_CMD_SHORT", 103, 8), ("CONFIG_GAUGE_ON", 105, 8), ("CONFIG_GAUGE_OFF", 106, 8),
    ("CONFIG_RESET", 111, 8), ("CONFIG_MEMORY", 112, 8),
    ("CONFIG_OPTIMUM", 114, 8), ("CONFIG_EMPTY", 115, 8),
    ("CONFIG_CONFIRM", 213, 5), ("CONFIG_BACK", 225, 5),
    # colour screen panel (the control pad and SELECT are sprites: button_gba.asm)
    ("CONFIG_PANEL_COLOR", 277, 4), ("CONFIG_PANEL_MORE", 223, 4),
    ("CONFIG_PANEL_LESS", 224, 4), ("CONFIG_PANEL_DEFAULT", 222, 6),
    # config names and help texts, in the GBA list's order (menu/config_gba.asm);
    # ("line", string, line): one line of a GBA help text
    ("CONFIG_NAME_0", 86, 19), ("CONFIG_NAME_1", 89, 19), ("CONFIG_NAME_2", 215, 19), ("CONFIG_NAME_3", 101, 19), ("CONFIG_NAME_4", 104, 19), ("CONFIG_NAME_5", 113, 19),
    ("CONFIG_NAME_6", 110, 19), ("CONFIG_NAME_7", 217, 19), ("CONFIG_NAME_8", 221, 19), ("CONFIG_NAME_9", 269, 19), ("CONFIG_NAME_10", 270, 19), ("CONFIG_NAME_11", 271, 19), ("CONFIG_NAME_12", 226, 19),
    ("CONFIG_HELP_0_0", ("line", 178, 0), 19), ("CONFIG_HELP_0_1", ("line", 178, 1), 19), ("CONFIG_HELP_0_2", ("line", 178, 2), 19),
    ("CONFIG_HELP_1_0", ("line", 181, 0), 19), ("CONFIG_HELP_1_1", ("line", 181, 1), 19), ("CONFIG_HELP_1_2", ("line", 181, 2), 19),
    ("CONFIG_HELP_2_0", ("line", 183, 0), 19), ("CONFIG_HELP_2_1", ("line", 183, 1), 19), ("CONFIG_HELP_2_2", ("line", 183, 2), 19),
    ("CONFIG_HELP_3_0", ("line", 185, 0), 19), ("CONFIG_HELP_3_1", ("line", 185, 1), 19), ("CONFIG_HELP_3_2", ("line", 185, 2), 19),
    ("CONFIG_HELP_4_0", ("line", 188, 0), 19), ("CONFIG_HELP_4_1", ("line", 188, 1), 19), ("CONFIG_HELP_4_2", ("line", 188, 2), 19),
    ("CONFIG_HELP_5_0", ("line", 191, 0), 19), ("CONFIG_HELP_5_1", ("line", 191, 1), 19), ("CONFIG_HELP_5_2", ("line", 191, 2), 19),
    ("CONFIG_HELP_6_0", ("line", 194, 0), 19), ("CONFIG_HELP_6_1", ("line", 194, 1), 19), ("CONFIG_HELP_6_2", ("line", 194, 2), 19),
    ("CONFIG_HELP_7_0", ("line", 197, 0), 19), ("CONFIG_HELP_7_1", ("line", 197, 1), 19), ("CONFIG_HELP_7_2", ("line", 197, 2), 19),
    ("CONFIG_HELP_8_0", ("line", 203, 0), 19), ("CONFIG_HELP_8_1", ("line", 203, 1), 19), ("CONFIG_HELP_8_2", ("line", 203, 2), 19),
    ("CONFIG_HELP_9_0", ("line", 204, 0), 19), ("CONFIG_HELP_9_1", ("line", 204, 1), 19), ("CONFIG_HELP_9_2", ("line", 204, 2), 19),
    ("CONFIG_HELP_10_0", ("line", 205, 0), 19), ("CONFIG_HELP_10_1", ("line", 205, 1), 19), ("CONFIG_HELP_10_2", ("line", 205, 2), 19),
    ("CONFIG_HELP_11_0", ("line", 206, 0), 19), ("CONFIG_HELP_11_1", ("line", 206, 1), 19), ("CONFIG_HELP_11_2", ("line", 206, 2), 19),
    ("CONFIG_HELP_12_0", ("line", 207, 0), 19), ("CONFIG_HELP_12_1", ("line", 207, 1), 19), ("CONFIG_HELP_12_2", ("line", 207, 2), 19),
    ("CONFIG_VHELP_0_0", ("line", 180, 0), 19), ("CONFIG_VHELP_0_1", ("line", 180, 1), 19), ("CONFIG_VHELP_0_2", ("line", 180, 2), 19),
    ("CONFIG_VHELP_1_0", ("line", 179, 0), 19), ("CONFIG_VHELP_1_1", ("line", 179, 1), 19), ("CONFIG_VHELP_1_2", ("line", 179, 2), 19),
    ("CONFIG_VHELP_2_0", ("line", 182, 0), 19), ("CONFIG_VHELP_2_1", ("line", 182, 1), 19), ("CONFIG_VHELP_2_2", ("line", 182, 2), 19),
    ("CONFIG_VHELP_3_0", ("line", 184, 0), 19), ("CONFIG_VHELP_3_1", ("line", 184, 1), 19), ("CONFIG_VHELP_3_2", ("line", 184, 2), 19),
    ("CONFIG_VHELP_4_0", ("line", 186, 0), 19), ("CONFIG_VHELP_4_1", ("line", 186, 1), 19), ("CONFIG_VHELP_4_2", ("line", 186, 2), 19),
    ("CONFIG_VHELP_5_0", ("line", 187, 0), 19), ("CONFIG_VHELP_5_1", ("line", 187, 1), 19), ("CONFIG_VHELP_5_2", ("line", 187, 2), 19),
    ("CONFIG_VHELP_6_0", ("line", 189, 0), 19), ("CONFIG_VHELP_6_1", ("line", 189, 1), 19), ("CONFIG_VHELP_6_2", ("line", 189, 2), 19),
    ("CONFIG_VHELP_7_0", ("line", 190, 0), 19), ("CONFIG_VHELP_7_1", ("line", 190, 1), 19), ("CONFIG_VHELP_7_2", ("line", 190, 2), 19),
    ("CONFIG_VHELP_8_0", ("line", 192, 0), 19), ("CONFIG_VHELP_8_1", ("line", 192, 1), 19), ("CONFIG_VHELP_8_2", ("line", 192, 2), 19),
    ("CONFIG_VHELP_9_0", ("line", 193, 0), 19), ("CONFIG_VHELP_9_1", ("line", 193, 1), 19), ("CONFIG_VHELP_9_2", ("line", 193, 2), 19),
    ("CONFIG_VHELP_10_0", ("line", 195, 0), 19), ("CONFIG_VHELP_10_1", ("line", 195, 1), 19), ("CONFIG_VHELP_10_2", ("line", 195, 2), 19),
    ("CONFIG_VHELP_11_0", ("line", 196, 0), 19), ("CONFIG_VHELP_11_1", ("line", 196, 1), 19), ("CONFIG_VHELP_11_2", ("line", 196, 2), 19),
    ("CONFIG_VHELP_12_0", ("line", 198, 0), 19), ("CONFIG_VHELP_12_1", ("line", 198, 1), 19), ("CONFIG_VHELP_12_2", ("line", 198, 2), 19),
    ("CONFIG_VHELP_13_0", ("line", 199, 0), 19), ("CONFIG_VHELP_13_1", ("line", 199, 1), 19), ("CONFIG_VHELP_13_2", ("line", 199, 2), 19),
    # party select
    ("PARTY_TITLE", 40, 7), ("PARTY_MSG_1", 241, 19), ("PARTY_MSG_2", 242, 19),
    ("PARTY_MSG_3", 243, 19), ("PARTY_ERROR_MSG2", 244, 19),
    ("PARTY_ERROR_MSG1", 245, 19), ("PARTY_ERROR_MSG3", 246, 19),
    # colosseum, name change, final battle order
    ("COLOSSEUM_ITEM_TITLE", 147, 11), ("COLOSSEUM_ITEM_MSG", 148, 17),
    ("COLOSSEUM_CHAR_MSG", 264, 20), ("NAME_CHANGE_MSG", 248, 21),
    ("FINAL_ORDER_MSG", 247, 20),
] + [(f"CHAR_CLASS_{i}", 649 + i, 7) for i in range(18)]   # classes (menu/main_gba.asm)

# location names (main menu window, menu/main_gba.asm): menu bank 2034 + map,
# for the SNES maps and the 16 new ones; two lines, 9 cells each
LOC_FIRST, LOC_MAPS, LOC_CELLS = 2034, 0x1AF, 9


# the GBA's button icons in the config help texts, as SNES words (the battle
# menu reads the same buttons: btlgfx/cursor.asm)
HELP_BUTTONS = {"{0B7}": "Up", "{0B9}": "Down", "{0BA}": "Left",
                "{0B8}": "Right", "{0B6}": "Control Pad"}


def menu_label_text(raw):
    text = re.sub(r"\{[0-9A-F]{3}\}", " ", raw)       # codes (item name, newline)
    text = " ".join(text.split())
    return text.replace("...", "_")                   # the menu ellipsis


def write_menu_text(banks):
    sys.path.insert(0, os.path.join(HERE, "romtools"))
    import romtools as rt
    font = open(os.path.join(ROOT, "assets", "data", "vwf", "menu_font.bin"), "rb").read()
    codec = rt.TextCodec()
    for t in ("null_terminated_en", "text_en", "small_symbols_en"):
        codec.load_char_table(os.path.join(HERE, "char_table", t + ".json"))

    def width(text):
        w = 0
        for c in codec.encode(text):
            g = font[(c - 0x80) * 17] if c >= 0x80 else 0
            w += g if g else 8
        return w

    dec, ptrs, end = banks["menu"]

    def gba(i):
        if isinstance(i, str):
            return i
        return menu_label_text(gba_text.decode(g_rom, ptrs[i], dec, end))

    out, kept = [], []
    for name, spec, cells in MENU_LABELS:
        if isinstance(spec, tuple) and spec[0] == "line":
            raw = gba_text.decode(g_rom, ptrs[spec[1]], dec, end)
            for code, word in HELP_BUTTONS.items():
                raw = raw.replace(code, word)
            parts = raw.split("{09D}")
            text = menu_label_text(parts[spec[2]]) if spec[2] < len(parts) else ""
        elif isinstance(spec, tuple) and all(isinstance(i, int) for i in spec):
            text = "  ".join(gba(i) for i in spec)
        elif isinstance(spec, tuple):
            text = "".join(gba(i) for i in spec)
        else:
            text = gba(spec)
        if "{" in text or (cells and width(text) > cells * 8 - 1):
            kept.append(f"{name} ({text}, {width(text)} px > {cells * 8 - 1})")
            continue
        out.append(f"{name}\t{cells}\t{text}")
    dst = os.path.join(ROOT, "assets", "text_gba", "menu_text.en.txt")
    open(dst, "w", encoding="utf-8").write("\n".join(out) + "\n")
    print(f"{dst}: {len(out)} labels")
    if kept:
        print("menu labels kept (too wide): " + "; ".join(kept))


def write_locations(banks):
    """assets/data/vwf/locations.bin: LOC_MAPS words (offset of the map's
    record, 0: no name), then the records: two lines, each VWF_FIT, cells,
    text, $00 (an empty second line: one-line name)."""
    sys.path.insert(0, os.path.join(HERE, "romtools"))
    import romtools as rt
    font = open(os.path.join(ROOT, "assets", "data", "vwf", "menu_font.bin"), "rb").read()
    codec = rt.TextCodec()
    for t in ("null_terminated_en", "text_en", "small_symbols_en"):
        codec.load_char_table(os.path.join(HERE, "char_table", t + ".json"))

    def width(code):
        return sum((font[(c - 0x80) * 17] if c >= 0x80 else 0) or 8 for c in code)

    dec, ptrs, end = banks["menu"]
    head = bytearray(2 * LOC_MAPS)
    body, seen, wide = bytearray(), {}, []
    for m in range(LOC_MAPS):
        raw = gba_text.decode(g_rom, ptrs[LOC_FIRST + m], dec, end)
        lines = [menu_label_text(x) for x in raw.split("{09D}")]
        lines = [x for x in lines if x][:2]
        if not lines:
            continue
        key = tuple(lines)
        if key not in seen:
            rec = bytearray()
            for line in (lines + [""])[:2]:
                code = bytes(codec.encode(line)) if line else b""
                if width(code) > LOC_CELLS * 8:
                    wide.append(line)
                rec += bytes([0x10, LOC_CELLS]) + code + b"\0"
            seen[key] = len(head) + len(body)
            body += rec
        head[2 * m:2 * m + 2] = seen[key].to_bytes(2, "little")
    dst = os.path.join(ROOT, "assets", "data", "vwf", "locations.bin")
    open(dst, "wb").write(head + body)
    print(f"{dst}: {len(seen)} names, {len(head) + len(body)} bytes")
    if wide:
        print("location lines too wide: " + "; ".join(wide))


def main():
    global g_rom
    g = g_rom = open(sys.argv[1], "rb").read()
    banks = {"main": (gba_text.load_table(g), gba_text.strings(g), None),
             "menu": (gba_text.load_table(g, gba_text.MENU_FONT),
                      gba_text.strings(g, gba_text.MENU_BANK), gba_text.MENU_END)}
    global NEW_ONLY
    args = sys.argv[2:]
    if "--all" in args:
        NEW_ONLY = False
        args = [a for a in args if a != "--all"]
    done = args or EXCLUSIVE
    for name in done:
        import_list(g, banks, name)
    if any(n in NAMES for n in done):
        for name in NAMES:
            if name not in done:
                import_list(g, banks, name, write=False)
        write_long_names()
    if not args:
        write_menu_text(banks)
        write_locations(banks)


if __name__ == "__main__":
    main()
