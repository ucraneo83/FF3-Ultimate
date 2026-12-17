#!/usr/bin/env python3
# segdiff.py: split the SNES code and Advance's translation at every return (rts/rtl vs the
# translated "ldmia r5!,{r1}; bx r1"), align the pieces in order (banded DP on token
# similarity), and report the pieces that differ, with a token diff.
# usage: segdiff.py SNES_START SNES_END GBA_START GBA_END [min_ratio]
import sys, struct, difflib
import engdiff as E

def snes_segments(a0, a1):
    segs = []; cur = []; start = a0; m = x = 1; a = a0
    while a < a1:
        o = E.S[a]; mn, mode = E.MODES.get(o, ('?', 'imp'))
        n = (2 if m else 3) if mode == 'imm_m' else (2 if x else 3) if mode == 'imm_x' else E.SIZE[mode]
        # reuse the token logic on this one instruction
        t = E.snes_tokens_state(a, m, x)
        cur.extend(t[0]); m, x = t[1], t[2]
        a += n
        if o in (0x60, 0x6b, 0x40):
            segs.append((start, a, cur)); cur = []; start = a
    if cur: segs.append((start, a1, cur))
    return segs

def gba_segments(g0, g1):
    segs = []; start = g0; i = g0
    while i < g1 - 2:
        if struct.unpack_from('<HH', E.G, i) == (0xcd02, 0x4708):
            segs.append((start, i + 4, E.gba_tokens(start, i + 4))); start = i + 4; i += 4
        else: i += 2
    return segs

def sim(a, b):
    if not a and not b: return 1.0
    if not a or not b: return 0.0
    return difflib.SequenceMatcher(None, a, b, autojunk=False).ratio()

def align(ss, gs, band=120):
    n, m = len(ss), len(gs)
    sa = [[t for t, _ in s[2]] for s in ss]; ga = [[t for t, _ in g[2]] for g in gs]
    NEG = -1e9; GAP = -0.3
    score = {}; back = {}
    score[(0, 0)] = 0.0
    for i in range(n + 1):
        c = int(i * m / max(n, 1))
        for j in range(max(0, c - band), min(m, c + band) + 1):
            if i == 0 and j == 0: continue
            best = NEG; bk = None
            if i > 0 and j > 0 and (i - 1, j - 1) in score:
                v = score[(i - 1, j - 1)] + (sim(sa[i - 1], ga[j - 1]) * 2 - 0.5)
                if v > best: best, bk = v, 'd'
            if i > 0 and (i - 1, j) in score:
                v = score[(i - 1, j)] + GAP
                if v > best: best, bk = v, 'u'
            if j > 0 and (i, j - 1) in score:
                v = score[(i, j - 1)] + GAP
                if v > best: best, bk = v, 'l'
            if bk: score[(i, j)] = best; back[(i, j)] = bk
    # trace back from (n, m)
    i, j = n, m; pairs = []
    if (i, j) not in back: raise SystemExit('band too narrow')
    while i > 0 or j > 0:
        b = back[(i, j)]
        if b == 'd': pairs.append((i - 1, j - 1)); i -= 1; j -= 1
        elif b == 'u': pairs.append((i - 1, None)); i -= 1
        else: pairs.append((None, j - 1)); j -= 1
    return pairs[::-1]

if __name__ == '__main__':
    s0, s1, g0, g1 = (int(v, 16) for v in sys.argv[1:5])
    lim = float(sys.argv[5]) if len(sys.argv) > 5 else 0.999
    import listing, os
    lst = os.environ.get("LST")
    if lst:
        seg, base = os.environ.get("SEG", "battle_code"), int(os.environ.get("BASE", "20000"), 16)
        ss = [x for x in listing.segments(listing.instructions(lst, seg, base)) if s0 <= x[0] < s1]
    else: ss = snes_segments(s0, s1)
    gs = gba_segments(g0, g1)
    print('segments: snes %d gba %d' % (len(ss), len(gs)))
    pairs = align(ss, gs)
    same = 0
    for p, q in pairs:
        if p is not None and q is not None:
            a, b = ss[p][2], gs[q][2]
            r = sim([t for t, _ in a], [t for t, _ in b])
            if r >= lim: same += 1; continue
            print('== snes %06X-%06X  gba %06X-%06X  ratio %.2f' % (0xC00000 + ss[p][0], 0xC00000 + ss[p][1], gs[q][0], gs[q][1], r))
            sm = difflib.SequenceMatcher(None, [t for t, _ in a], [t for t, _ in b], autojunk=False)
            for tag, i1, i2, j1, j2 in sm.get_opcodes():
                if tag == 'equal': continue
                sa = '%06X' % (0xC00000 + a[i1][1]) if i1 < len(a) else 'end'
                ga = '%06X' % b[j1][1] if j1 < len(b) else 'end'
                print('   %-7s snes %s %-36s | gba %s %s' % (tag, sa, ' '.join(t for t, _ in a[i1:i2])[:36], ga, ' '.join(t for t, _ in b[j1:j2])[:50]))
        elif p is not None:
            if ss[p][2]: print('-- snes only %06X-%06X (%d tokens)' % (0xC00000 + ss[p][0], 0xC00000 + ss[p][1], len(ss[p][2])))
        else:
            if gs[q][2]: print('++ gba only %06X-%06X (%d tokens): %s' % (gs[q][0], gs[q][1], len(gs[q][2]), ' '.join(t for t, _ in gs[q][2])[:80]))
    print('identical pairs: %d' % same)
