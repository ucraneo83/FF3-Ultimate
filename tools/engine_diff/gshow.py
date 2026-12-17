#!/usr/bin/env python3
# gshow.py START END: Advance translated code as pseudo-65816 (literals resolved), compact
import os, sys, struct
G = open(os.path.expanduser(os.environ.get('GBA_ROM', '~/ff6a.gba')), 'rb').read()
a0, a1 = int(sys.argv[1], 16), int(sys.argv[2], 16)
i = a0; out = []
while i < a1:
    h = struct.unpack_from('<H', G, i)[0]
    if h >> 11 == 0b01001:
        lit = ((i + 4) & ~3) + (h & 0xff) * 4; v = struct.unpack_from('<I', G, lit)[0]
        nx = struct.unpack_from('<H', G, i + 2)[0]
        idx = ',y' if nx == 0x79b0 else ',x' if nx == 0x7930 else ''
        out.append('%05X ref %s%s' % (i, ('$%04X' % (v & 0xffff)) if v >> 16 == 0x200 else hex(v), idx))
    elif h >> 11 == 0b00100 and (h >> 8) & 7 in (0, 1):
        nx = struct.unpack_from('<H', G, i + 2)[0]
        if nx not in (0x4681, 0x7170, 0x71f0): out.append('%05X #$%02X' % (i, h & 0xff))
    elif h >> 11 == 0x1e:
        h2 = struct.unpack_from('<H', G, i + 2)[0]
        off = ((h & 0x7ff) << 12) | ((h2 & 0x7ff) << 1)
        if off & 0x400000: off -= 0x800000
        t = i + 4 + off
        if t != 0x134b14: out.append('%05X call %X' % (i, t))
        i += 4; continue
    elif h == 0xcd02: out.append('%05X rts' % i)
    elif h >> 12 == 0xd and (h >> 8) & 0xf < 0xe: out.append('%05X b%s' % (i, ['eq','ne','cs','cc','mi','pl','vs','vc','hi','ls','ge','lt','gt','le'][(h >> 8) & 0xf]))
    elif h >> 11 == 0b11100: out.append('%05X bra' % i)
    elif h == 0x4008: out.append('%05X  and')
    elif h == 0x4048: out.append('%05X  eor')
    elif (h & 0xffc0) == 0x4300 or h == 0x4302: out.append('%05X  ora')
    i += 2
print('  '.join(x.split(' ', 1)[1] for x in out))
