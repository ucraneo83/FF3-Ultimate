#!/usr/bin/env python3
"""Merge a text list with its FF6 Advance additions and write it to stdout.

Usage: merge_text_ex.py assets/text/<name>.<lang>.txt [assets/text_ex/<name>.<lang>.txt]
                        [assets/text_gba/<name>.<lang>.txt]

The text_ex file is appended to the base file. A line "#truncate:N" in the
text_ex file first cuts the base list down to its first N "#text" items
(used to drop the blank padding items some lists end with).

A text_gba file (made by tools/gba_text_import.py from base + text_ex and the
GBA ROM) is already the complete list: it is written out unchanged.
"""
import sys

gba = [a for a in sys.argv[2:] if "/text_gba/" in a.replace("\\", "/")]
if gba:
    sys.stdout.buffer.write(open(gba[0], "rb").read())
    sys.exit(0)

base = open(sys.argv[1], "rb").read().split(b"\n")
ex = open(sys.argv[2], "rb").read().split(b"\n") if len(sys.argv) > 2 else []

keep = None
ex_lines = []
for line in ex:
    if line.startswith(b"#truncate:"):
        keep = int(line.split(b":")[1])
    else:
        ex_lines.append(line)

if keep is not None:
    count = 0
    for i, line in enumerate(base):
        if line.startswith(b"#text"):
            if count == keep:
                base = base[:i]
                break
            count += 1
    else:
        sys.exit(f"{sys.argv[1]}: fewer than {keep} items, can't truncate")

out = b"\n".join(base)
if ex_lines:
    if not out.endswith(b"\n"):
        out += b"\n"
    out += b"\n".join(ex_lines)
sys.stdout.buffer.write(out)
