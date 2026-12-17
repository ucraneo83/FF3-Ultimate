#!/usr/bin/env python3
# pair.py S0 S1 G0 G1: token diff of one SNES range (exact listing tokens) against one GBA range
import sys, difflib, listing, engdiff as E
import os
LST = os.environ.get('LST', os.path.expanduser(os.environ.get('FF6_MAIN', '~/ff6-main')) + '/build/en/lst/battle.lst')
s0, s1, g0, g1 = (int(v, 16) for v in sys.argv[1:5])
st = []
for a, n in listing.instructions(LST, 'battle_code', 0x020000):
    if s0 <= a < s1: st += listing.tok(a, n)
gt = E.gba_tokens(g0, g1)
sm = difflib.SequenceMatcher(None, [t for t, _ in st], [t for t, _ in gt], autojunk=False)
print('snes %d gba %d ratio %.3f' % (len(st), len(gt), sm.ratio()))
for tag, i1, i2, j1, j2 in sm.get_opcodes():
    if tag == 'equal': continue
    sa = '%06X' % (0xC00000 + st[i1][1]) if i1 < len(st) else 'end'
    ga = '%06X' % gt[j1][1] if j1 < len(gt) else 'end'
    print('  %-7s snes %s %-40s | gba %s %s' % (tag, sa, ' '.join(t for t, _ in st[i1:i2])[:40], ga, ' '.join(t for t, _ in gt[j1:j2])[:70]))
