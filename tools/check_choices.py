#!/usr/bin/env python3
# check_choices.py: every event `choice` against the {choice} markers of the dialogue
# shown just before it (port text after the Advance import; Advance's own dialogues
# 3084+ from assets/text_gba). Exit 1 on a mismatch. Run by make check.
import re, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..') + os.sep
txt = open(ROOT + 'assets/text/dlg.en.txt', encoding='utf-8').read()
dlg = {}
for extra in ('assets/text_gba/dlg.en.txt',):
    t2 = open(ROOT + extra, encoding='utf-8').read()
    for m in re.finditer(r'^#text:DLG_(\d+)\n(.*?)(?=^#text:|\Z)', t2, re.S | re.M):
        if int(m.group(1)) >= 3084: dlg[int(m.group(1))] = m.group(2)
for m in re.finditer(r'^#text:DLG_(\d+)\n(.*?)(?=^#text:|\Z)', txt, re.S | re.M):
    dlg[int(m.group(1))] = m.group(2)

bad = ok = 0
for path in ('src/event/event_main.asm', 'assets/data/field_ex/event_ex.asm'):
    last = None
    for n, line in enumerate(open(ROOT + path, encoding='utf-8'), 1):
        s = line.split(';')[0].strip()
        m = re.match(r'dlg\s+DLG_(\d+)', s)
        if m:
            last = (int(m.group(1)), n)
            continue
        m = re.match(r'choice\s+(.*)', s)
        if m:
            targets = [t for t in m.group(1).split(',') if t.strip()]
            if last is None:
                print(f'{path}:{n}: choice with no dlg before it'); bad += 1; continue
            d, dn = last
            text = dlg.get(d, '')
            # the options are on the last page of the dialogue
            page = re.split(r'\{page\}', text)[-1]
            k = page.count('{choice}')
            if k != len(targets):
                bad += 1
                print(f'{path}:{n}: DLG_{d} has {k} choice marks on its last page, event has {len(targets)} branches')
                print('    ', page.strip().replace('\n', ' ')[:160])
            else:
                ok += 1
print(f'{ok} choices match, {bad} do not')
raise SystemExit(1 if bad else 0)
