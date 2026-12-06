"""Pixel widths of text lines in the SNES large (dialogue/battle message) font.

  from snes_text_width import line_width
  python3 -I snes_text_width.py <text file>...   -> widest lines of each SNES text file

Widths come from FontWidth in src/gfx/font_gfx.asm (indexed by dialog_en codes).
Escape codes count as 0 except names (6 letters x 8) and items (13 x 8): estimates.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def _load():
    src = open(os.path.join(HERE, "..", "src", "gfx", "font_gfx.asm")).read()
    block = src.split("FontWidth:", 1)[1].split(".else", 1)[0]
    widths = []
    for line in block.splitlines():
        line = line.split(";", 1)[0]
        if ".byte" in line:
            widths += [int(v) for v in line.split(".byte", 1)[1].split(",")]
        elif ".incbin" in line:       # ff6 advance: GBA dialogue font widths ($20-$7f)
            path = line.split('"')[1]
            widths += list(open(os.path.join(HERE, "..", path), "rb").read())
    assert len(widths) == 256, len(widths)
    tbl = json.load(open(os.path.join(HERE, "char_table", "dialog_en.json")))
    out = {}
    for code, ch in tbl.items():
        for c in (ch if isinstance(ch, list) else [ch]):
            out[c] = widths[int(code, 16)]
    out[" "] = widths[0x7F]
    return out


WIDTH = _load()
VAR_WIDTH = {"terra": 48, "locke": 48, "cyan": 48, "shadow": 48, "edgar": 48, "sabin": 48, "celes": 48,
             "strago": 48, "relm": 48, "setzer": 48, "mog": 48, "gau": 48, "gogo": 48, "umaro": 48,
             "var_char": 48, "var_item": 104, "var_attack": 80, "var_cmd": 56, "var0": 40, "var1": 40,
             "gp": 40, "item": 104, "spell": 56}


def line_width(s):
    w = 0
    for tok in re.findall(r"\{[^}]*\}|``|''|.", s):
        if tok in WIDTH:             # symbol letters such as {note}
            w += WIDTH[tok]
        elif tok.startswith("{tab:"):
            w += WIDTH[" "] * int(tok[5:-1])
        elif tok.startswith("{"):
            w += VAR_WIDTH.get(tok[1:-1].split(":")[0], 0)
        else:
            w += WIDTH.get(tok, 8)
    return w


def main():
    for path in sys.argv[1:]:
        lines = []
        cur = None
        for ln in open(path, encoding="utf-8"):
            ln = ln.rstrip("\n")
            if ln.startswith("#text"):
                cur = []
                lines.append(cur)
            elif cur is not None and ln and not ln.startswith("#"):
                cur.append(ln)
        ws = sorted(((line_width(p), p) for e in lines for p in re.split(r"\{n\}", "".join(e))), reverse=True)
        print(os.path.basename(path), "widest:", ", ".join(f"{w}" for w, _ in ws[:8]))
        for w, p in ws[:3]:
            print(f"    {w}: {p}")


if __name__ == "__main__":
    main()
