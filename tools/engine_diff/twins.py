#!/usr/bin/env python3
# twins.py LISTING SEGMENT BASE GBA_START GBA_END [file.asm ...]: finds each SNES routine's twin in
# Advance's code by the RAM and constants it uses, wherever it is, and prints what differs.
# SNESROM must be the rom that belongs to the listing (the main branch build). RAW=1: no noise filter.
# e.g. SNESROM=~/ff6-main/build/en/rom/ff6-en.sfc twins.py field.lst field_code 0 200 60000
import sys, os, re, collections, difflib, bisect
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import engdiff as E, listing
lst, seg, base, g0, g1 = os.path.expanduser('~/ff6-main/build/en/lst/' + sys.argv[1]), sys.argv[2], int(sys.argv[3], 16), int(sys.argv[4], 16), int(sys.argv[5], 16)
flt = sys.argv[6:]; NOISE = not os.environ.get('RAW')
ss = listing.segments(listing.instructions(lst, seg, base))
Z = {'I0', 'I1', 'J', 'IFFFF', 'IFF'}
def clean(t): return [(q, a) for q, a in t if q not in Z]
E._pools(0, 0x180000)
gt = clean(E.gba_tokens(g0, g1)); gq = [q for q, _ in gt]
IDX = collections.defaultdict(list)
for i in range(len(gq) - 1): IDX[gq[i], gq[i + 1]].append(i)
# labels from the listing itself (its offsets are the ones of its own build)
lab = []; fn = '?'; name = ''; cur = None; stack = []
for l in open(lst, errors='replace'):
    m = re.search(r';\s*\|?\s*file:\s*(\S+)', l)
    if m: fn = m.group(1)
    m = listing.LINE.match(l.rstrip('\n'))
    if not m: continue
    t = m.group(3).strip()
    if t.startswith('.pushseg'): stack.append(cur)
    elif t.startswith('.popseg'): cur = stack.pop()
    q = re.match(r'\.segment\s+"([^"]+)"', t)
    if q: cur = q.group(1)
    if cur != seg: continue
    q = re.match(r'(?:\.proc\s+)?([A-Za-z_]\w*)\s*:', t) or re.match(r'\.proc\s+(\w+)', t)
    if q: name = q.group(1)
    q = re.match(r'@([0-9a-f]{4}):', t); lab.append((base + int(m.group(1), 16), fn, int(q.group(1), 16) if q else 0, name))
lab.sort(key=lambda t: t[0]); keys = [x[0] for x in lab]
def where(a):
    i = bisect.bisect_right(keys, a) - 1; return lab[i] if i >= 0 else (0, '?', 0, '?')
tot = collections.Counter()
for a0, a1, t in ss:
    w = where(a0); t = clean(t)
    if flt and w[1] not in flt: continue
    if len(t) < 3: tot['short'] += 1; continue
    q = [x for x, _ in t]; V = collections.Counter()
    for i in range(len(q) - 1):
        L = IDX.get((q[i], q[i + 1]), ())
        if len(L) > 60: continue
        for j in L: V[(j - i) // 8] += 1
    best = (0, None)
    for k, v in V.most_common(6):
        lo = max(0, k * 8 - 12); hi = min(len(gq), k * 8 + int(len(q) * 1.35) + 24)
        sm = difflib.SequenceMatcher(None, q, gq[lo:hi], autojunk=False); mb = [b for b in sm.get_matching_blocks() if b.size]
        r = sum(b.size for b in mb) / len(q)
        if r > best[0]: best = (r, lo, hi, sm, mb)
    if best[1] is None: tot['none'] += 1; print(f'-- {w[1]} @{w[2]:04x} {w[3]} n={len(q)} NO TWIN: {" ".join(q)[:150]}'); continue
    r, lo, hi, sm, mb = best
    s, e = mb[0].b, mb[-1].b + mb[-1].size
    d = []
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == 'equal' or j2 <= s and tag == 'insert' or j1 >= e and tag == 'insert': continue
        if tag == 'replace' and j1 < s: j1 = s if i1 == 0 else j1
        x, y = q[i1:i2], gq[lo + max(j1, s if i1 == 0 else j1):lo + min(j2, e if i2 == len(q) else j2)]
        hw = lambda t: re.match(r'A(21|42|43)..$|I[C-E][0-9A-F]$|I[0-9A-F]{4,}$|A[C-F][0-9A-F]$', t)
        if NOISE:
            x, y = [t for t in x if not hw(t)], [t for t in y if not hw(t)]
            y = [t for t in y if not (t[0] == 'I' and len(t) > 3 and any(int(t[1:], 16) in (int(u[1:], 16) << k for k in range(9)) for u in x if u[0] == 'I'))]
            if not x and not y or not y and all(t in ('I7F', 'I3F', 'ICF', 'IF', 'IF0', 'I7', 'IC0') for t in x): continue
        d.append((' '.join(x)[:120] + ' | ' + ' '.join(y)[:160]))
    if not d: tot['same'] += 1; continue
    tot['differs'] += 1
    print(f'== {w[1]} @{w[2]:04x} {w[3]} gba {gt[lo + s][1]:06X}-{gt[lo + e - 1][1]:06X} {r:.2f} n={len(q)}: ' + ' ;; '.join(d))
print(dict(tot))
