#!/usr/bin/env python3
# engdiff.py: compare the SNES 65816 code of one bank with Advance's machine translation.
# Both sides are reduced to tokens: RAM addresses used (A xxxx), immediates (I xx), calls (J).
# usage: engdiff.py SNES_START SNES_END GBA_START GBA_END [context]
import struct, sys, difflib
import os
S = open(os.environ.get('SNESROM', os.path.join(os.path.dirname(__file__), '../../vanilla/ff3us-1.1.sfc')), 'rb').read()
G = open(os.path.expanduser(os.environ.get('GBA_ROM', '~/ff6a.gba')), 'rb').read()

# ---- 65816 linear disassembly (HiROM bank C0-C3 -> file offset) ----
MODES = {}  # opcode -> (mnemonic, mode)
def op(codes, mn, mode):
    for c in codes: MODES[c] = (mn, mode)
# modes: imp, imm_m, imm_x, imm8, dp, abs, absl, rel, rell
for mn, base in (('ora', 0x00), ('and', 0x20), ('eor', 0x40), ('adc', 0x60), ('sta', 0x80), ('lda', 0xa0), ('cmp', 0xc0), ('sbc', 0xe0)):
    op([base + 1, base + 5, base + 7, base + 0x11, base + 0x12, base + 0x15, base + 0x17], mn, 'dp')
    op([base + 3, base + 0x13], mn, 'sr')
    op([base + 0xd, base + 0x19, base + 0x1d], mn, 'abs')
    op([base + 0xf, base + 0x1f], mn, 'absl')
    if mn != 'sta': op([base + 9], mn, 'imm_m')
op([0x89], 'bit', 'imm_m'); op([0x24, 0x34], 'bit', 'dp'); op([0x2c, 0x3c], 'bit', 'abs')
op([0xa2], 'ldx', 'imm_x'); op([0xa0], 'ldy', 'imm_x'); op([0xe0], 'cpx', 'imm_x'); op([0xc0], 'cpy', 'imm_x')
op([0xa6, 0xb6], 'ldx', 'dp'); op([0xae, 0xbe], 'ldx', 'abs'); op([0xa4, 0xb4], 'ldy', 'dp'); op([0xac, 0xbc], 'ldy', 'abs')
op([0x86, 0x96], 'stx', 'dp'); op([0x8e], 'stx', 'abs'); op([0x84, 0x94], 'sty', 'dp'); op([0x8c], 'sty', 'abs')
op([0x64, 0x74], 'stz', 'dp'); op([0x9c, 0x9e], 'stz', 'abs')
op([0xe4], 'cpx', 'dp'); op([0xec], 'cpx', 'abs'); op([0xc4], 'cpy', 'dp'); op([0xcc], 'cpy', 'abs')
for mn, b in (('asl', 0x00), ('rol', 0x20), ('lsr', 0x40), ('ror', 0x60), ('dec', 0xc0), ('inc', 0xe0)):
    op([b + 6, b + 0x16], mn, 'dp'); op([b + 0xe, b + 0x1e], mn, 'abs')
op([0x04], 'tsb', 'dp'); op([0x0c], 'tsb', 'abs'); op([0x14], 'trb', 'dp'); op([0x1c], 'trb', 'abs')
op([0x20], 'jsr', 'abs'); op([0xfc], 'jsr', 'absx'); op([0x22], 'jsl', 'absl'); op([0x4c], 'jmp', 'abs'); op([0x7c, 0x6c], 'jmp', 'absx'); op([0x5c], 'jml', 'absl')
for c in (0x10, 0x30, 0x50, 0x70, 0x90, 0xb0, 0xd0, 0xf0, 0x80): op([c], 'b', 'rel')
op([0x82], 'brl', 'rell')
op([0xc2], 'rep', 'imm8'); op([0xe2], 'sep', 'imm8')
op([0xf4], 'pea', 'abs'); op([0x62], 'per', 'rell'); op([0xd4], 'pei', 'dp')
op([0x44, 0x54], 'mv', 'imm16'); op([0x00, 0x02], 'brk', 'imm8')
SIZE = {'sr': 2, 'imp': 1, 'imm8': 2, 'dp': 2, 'abs': 3, 'absx': 3, 'absl': 4, 'rel': 2, 'rell': 3, 'imm16': 3}

def snes_tokens(a0, a1):
    toks = []; m = x = 1; a = a0
    while a < a1:
        o = S[a]; mn, mode = MODES.get(o, ('?', 'imp'))
        if mode == 'imm_m': n = 2 if m else 3
        elif mode == 'imm_x': n = 2 if x else 3
        else: n = SIZE[mode]
        v = int.from_bytes(S[a + 1:a + n], 'little') if n > 1 else 0
        if mn == 'rep':
            if v & 0x20: m = 0
            if v & 0x10: x = 0
        elif mn == 'sep':
            if v & 0x20: m = 1
            if v & 0x10: x = 1
        elif mode in ('imm_m', 'imm_x'):
            toks.append(('I%X' % v, a))
        elif mode in ('dp', 'abs', 'absl') and mn not in ('jsr', 'jsl', 'jmp', 'jml', 'pea'):
            ad = v & 0xFFFF
            if mode == 'absl' and (v >> 16) not in (0x7e, 0x00): ad = None
            if ad is not None and (mode == 'dp' or ad < 0x8000):
                toks.append(('A%X' % ad, a))
                if mn == 'stz': toks.append(('I0', a))
        elif mn in ('jsr', 'jsl'):
            toks.append(('J', a))
        a += n
    return toks


def snes_tokens_state(a, m, x):
    o = S[a]; mn, mode = MODES.get(o, ('?', 'imp'))
    if mode == 'imm_m': n = 2 if m else 3
    elif mode == 'imm_x': n = 2 if x else 3
    else: n = SIZE[mode]
    v = int.from_bytes(S[a + 1:a + n], 'little') if n > 1 else 0
    toks = []
    if mn == 'rep':
        if v & 0x20: m = 0
        if v & 0x10: x = 0
    elif mn == 'sep':
        if v & 0x20: m = 1
        if v & 0x10: x = 1
    elif mode in ('imm_m', 'imm_x'): toks.append(('I%X' % v, a))
    elif mode in ('dp', 'abs', 'absl') and mn not in ('jsr', 'jsl', 'jmp', 'jml', 'pea'):
        ad = v & 0xFFFF
        if mode == 'absl' and (v >> 16) not in (0x7e, 0x00): ad = None
        if ad is not None and (mode == 'dp' or ad < 0x8000):
            toks.append(('A%X' % ad, a))
            if mn == 'stz': toks.append(('I0', a))
    elif mn in ('jsr', 'jsl'): toks.append(('J', a))
    elif mn == 'pea': toks += [('I%X' % (v >> 8), a), ('I%X' % (v & 0xff), a)]
    return toks, m, x

# ---- Thumb side ----
POOL = set()
def _pools(g0, g1):
    i = g0
    while i < g1:
        h = struct.unpack_from('<H', G, i)[0]
        if h >> 11 == 0b01001:
            lit = ((i + 4) & ~3) + (h & 0xff) * 4
            POOL.add(lit); POOL.add(lit + 2)
        i += 2

def gba_tokens(g0, g1):
    if not POOL: _pools(0x60000, 0x180000)
    toks = []; i = g0
    while i < g1:
        if i in POOL: i += 2; continue
        h = struct.unpack_from('<H', G, i)[0]
        if h >> 11 == 0b01001:                     # ldr rd,[pc,#imm]
            lit = ((i + 4) & ~3) + (h & 0xff) * 4
            v = struct.unpack_from('<I', G, lit)[0] if lit + 4 <= len(G) else 0
            if v >> 16 == 0x0200: toks.append(('A%X' % (v & 0xFFFF), i))
            elif v >> 24 == 0x08: pass
            elif v >> 16 == 0x0300: pass
            else:
                vv = v & 0xFFFF
                toks.append(('I%X' % vv, i))
        elif h >> 11 == 0b00100:                   # movs rd,#imm
            rd = (h >> 8) & 7; imm = h & 0xff
            if rd in (0, 1):
                nxt = struct.unpack_from('<H', G, i + 2)[0]
                if nxt == (0x0200 if rd == 0 else 0x0209):          # movs #hi; lsls #8; adds #lo
                    v = imm << 8; n3 = struct.unpack_from('<H', G, i + 4)[0]
                    if n3 >> 8 == 0x30 + rd: v |= n3 & 0xff; i += 2
                    toks.append(('I%X' % v, i)); i += 4; continue
                if not ((imm == 0 and rd == 0 and nxt in (0x7170, 0x71f0, 0x8030)) or nxt == 0x4681 or (rd == 0 and nxt == 0x4689)):   # x/y high byte clear (sep #$10)
                    toks.append(('I%X' % imm, i))
        elif h >> 11 == 0x1e and i + 2 < g1:      # bl
            h2 = struct.unpack_from('<H', G, i + 2)[0]
            off = ((h & 0x7ff) << 12) | ((h2 & 0x7ff) << 1)
            if off & 0x400000: off -= 0x800000
            t = i + 4 + off
            if t == 0x134b14:                      # push return address: next bl is a jsr
                toks.append(('J', i))
                i += 4
                h3 = struct.unpack_from('<H', G, i)[0]
                if h3 >> 11 == 0x1e: i += 4
                continue
            i += 4; continue
        i += 2
    return toks

if __name__ == '__main__':
    s0, s1, g0, g1 = (int(v, 16) for v in sys.argv[1:5])
    ctx = int(sys.argv[5]) if len(sys.argv) > 5 else 2
    st = snes_tokens(s0, s1); gt = gba_tokens(g0, g1)
    sm = difflib.SequenceMatcher(None, [t for t, _ in st], [t for t, _ in gt], autojunk=False)
    print('snes %d tokens, gba %d tokens, ratio %.3f' % (len(st), len(gt), sm.ratio()))
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == 'equal': continue
        sa = '%06X' % (0xC00000 + st[i1][1]) if i1 < len(st) else 'end'
        ga = '%06X' % gt[j1][1] if j1 < len(gt) else 'end'
        print('%-7s snes %s %-40s | gba %s %s' % (tag, sa, ' '.join(t for t, _ in st[i1:i2])[:40], ga, ' '.join(t for t, _ in gt[j1:j2])[:60]))

def blocks(s0, s1, g0, g1, minsize=12):
    st = snes_tokens(s0, s1); gt = gba_tokens(g0, g1)
    sm = difflib.SequenceMatcher(None, [t for t, _ in st], [t for t, _ in gt], autojunk=False)
    for b in sm.get_matching_blocks():
        if b.size >= minsize:
            print('match snes %06X gba %06X len %d' % (0xC00000 + st[b.a][1], gt[b.b][1], b.size))
