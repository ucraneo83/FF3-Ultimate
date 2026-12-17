#!/usr/bin/env python3
# report.py SEGDIFF_OUTPUT SRC_DIR: keep the segment diffs that are more than translation
# noise, name the source file/label of each, and flag those next to a LANG_EN block.
import re, sys, glob, os
segs = open(sys.argv[1]).read().split('\n== ')
labels = []
for f in glob.glob(os.path.join(sys.argv[2], '*.asm')):
    lines = open(f, errors='replace').read().split('\n')
    for n, l in enumerate(lines):
        m = re.match(r'^@([0-9a-f]{4}):', l)
        if m:
            near = '\n'.join(lines[max(0, n - 25):n + 25])
            labels.append((int(m.group(1), 16), os.path.basename(f), n + 1, 'LANG_EN' in near or 'LANG_JP' in near))
labels.sort()
def where(a):
    best = None
    for L in labels:
        if L[0] <= a: best = L
        else: break
    return best
NOISE = re.compile(r'^(I0|I1|J|IFFFF|I0 I0|I0 I1|I1 I0)?$')
for s in segs[1:]:
    head, *body = s.split('\n')
    keep = []
    for b in body:
        m = re.match(r'\s+(insert|delete|replace)\s+snes (\S+) (.*?)\s*\| gba (\S+) ?(.*)$', b)
        if not m: continue
        st, gt = m.group(3).strip(), m.group(5).strip()
        if NOISE.match(st) and NOISE.match(gt): continue
        keep.append(b)
    r = float(head.split()[-1])
    if keep and r >= 0.5:
        a = int(head.split()[1][:6], 16) & 0xFFFF
        w = where(a)
        tag = ' [near LANG_EN]' if w and w[3] else ''
        print('== %s   (%s:%d @%04x)%s' % (head, w[1], w[2], w[0], tag) if w else '== ' + head)
        for b in keep: print(b)
