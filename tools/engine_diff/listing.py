# listing.py: exact instruction boundaries of a ca65 module listing (one segment)
import re
import engdiff as E
LINE = re.compile(r'^([0-9A-F]{6})r\s+\d+\s{2}((?:[0-9A-Frr]{2} )*)\s*(.*)$')
def instructions(path, seg, base):
    out = []; cur = None; stack = []; groups = []; lastdata = False
    for l in open(path, errors='replace'):
        m = LINE.match(l.rstrip('\n'))
        if not m: continue
        off, bts, src = m.group(1), m.group(2).split(), m.group(3).strip()
        s = src.split(';')[0].strip()
        if s.startswith('.pushseg'): stack.append(cur); continue
        if s.startswith('.popseg'): cur = stack.pop(); continue
        mm = re.match(r'\.segment\s+"([^"]+)"', s)
        if mm: cur = mm.group(1); continue
        if cur != seg or not bts: continue
        if not src:                                  # bytes continued from the line above
            if not lastdata and groups and groups[-1][0] + groups[-1][1] == base + int(off, 16):
                groups[-1][1] += len(bts)
            continue
        body = re.sub(r'^@?\w+:\s*', '', s)
        lastdata = body.startswith('.')
        if lastdata: continue                        # data directives
        groups.append([base + int(off, 16), len(bts)])
    for a, n in groups:
        # one line may hold several instructions (macros): split by opcode sizes
        while n > 0:
            o = E.S[a]; mn, mode = E.MODES.get(o, ('?', 'imp'))
            if mode in ('imm_m', 'imm_x'): k = n if n <= 3 else 2
            else: k = E.SIZE[mode]
            k = min(k, n)
            out.append((a, k)); a += k; n -= k
    return out

def tok(a, n):
    o = E.S[a]; mn, mode = E.MODES.get(o, ('?', 'imp'))
    v = int.from_bytes(E.S[a + 1:a + n], 'little') if n > 1 else 0
    t = []
    if mode in ('imm_m', 'imm_x'): t.append(('I%X' % v, a))
    elif mode in ('dp', 'abs', 'absl') and mn not in ('jsr', 'jsl', 'jmp', 'jml', 'pea'):
        ad = v & 0xFFFF
        if mode == 'absl' and (v >> 16) not in (0x7e, 0x00): ad = None
        if ad is not None and (mode == 'dp' or ad < 0x8000):
            t.append(('A%X' % ad, a))
            if mn == 'stz': t.append(('I0', a))
    elif mn in ('jsr', 'jsl'): t.append(('J', a))
    elif mn == 'pea': t += [('I%X' % (v >> 8), a), ('I%X' % (v & 0xff), a)]
    return t

def segments(ins):
    segs = []; cur = []; start = ins[0][0] if ins else 0; prev = None
    for a, n in ins:
        if prev is not None and a != prev:      # gap (data): close the piece
            if cur: segs.append((start - 0x000000, prev, cur))
            cur = []; start = a
        cur += tok(a, n); prev = a + n
        if E.S[a] in (0x60, 0x6b, 0x40):
            segs.append((start, a + n, cur)); cur = []; start = a + n
    if cur: segs.append((start, prev, cur))
    return segs
