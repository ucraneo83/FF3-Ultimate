"""Print a monster's AI script bytes from a built ROM: check_ai.py <rom> <dbg> <monster hex> <offset> <count>"""
import re
import struct
import sys

rom = open(sys.argv[1], "rb").read()
sym = {}
for line in open(sys.argv[2]):
    m = re.search(r'name="(\w+)".*val=0x([0-9A-F]+)', line)
    if m and m.group(1) in ("AIScriptPtrs", "AIScript") and m.group(1) not in sym:
        sym[m.group(1)] = int(m.group(2), 16) - 0xC00000
mon, off, cnt = int(sys.argv[3], 16), int(sys.argv[4]), int(sys.argv[5])
p = struct.unpack_from("<H", rom, sym["AIScriptPtrs"] + mon * 2)[0]
print(rom[sym["AIScript"] + p + off: sym["AIScript"] + p + off + cnt].hex())
