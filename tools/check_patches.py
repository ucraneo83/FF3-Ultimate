"""Print a few GBA-patched bytes from a built ROM (usage: check_patches.py <rom> <dbg>)."""
import re
import sys

rom = open(sys.argv[1], "rb").read()
sym = {}
for line in open(sys.argv[2]):
    m = re.search(r'name="(\w+)".*val=0x([0-9A-F]+)', line)
    if m and m.group(1) in ("MonsterProp", "ItemProp", "MagicProp", "CharProp") and m.group(1) not in sym:
        sym[m.group(1)] = int(m.group(2), 16) - 0xC00000
mp, ip, mg, cp = sym["MonsterProp"], sym["ItemProp"], sym["MagicProp"], sym["CharProp"]
print("Ninja ($03) immune1 %02x (SNES 44)  special %02x (SNES 44)" % (rom[mp + 3 * 32 + 20], rom[mp + 3 * 32 + 31]))
print("Veteran ($FB) flags %02x (SNES 10)" % rom[mp + 0xFB * 32 + 18])
print("Heal Rod ($33) byte14 %02x (SNES 01)" % rom[ip + 0x33 * 30 + 14])
print("Atma Weapon ($1C) byte2 %02x (SNES 00)" % rom[ip + 0x1C * 30 + 2])
print("Raise ($30) byte13 %02x (SNES 20)" % rom[mg + 0x30 * 14 + 13])
print("char 9 byte17 %02x (SNES 6e)" % rom[cp + 9 * 22 + 17])
