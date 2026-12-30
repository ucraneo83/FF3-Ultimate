#!/usr/bin/env python3
"""Run the scripted checks of test/checks.txt and print PASS/FAIL (make check).

Each check boots a ROM in the Mesen2 harness with test/check.lua and compares:
  hash@F        video memory (VRAM, palettes, sprites) at frame F with
                test/check_golden.txt (bless to record)
  ram@F:ADDR=XX work ram at frame F (hex bytes, "??" matches anything)
  bank@F=XX     the CPU's program bank at hash frame F (C3: in a menu)
  rom           the CPU is in ROM at every hashed frame and at the end (no crash)
                (not with the expectation "ramcode": the title and the cutscenes run from RAM)

Usage: python3 -I tools/run_checks.py [--bless] [--shots] [-j N] [name ...]
  --bless   record the current screen hashes as the expected ones (after looking at
            the screenshots: run with --shots, they go to build/check/<name>/)
  MESENH    path of the harness (default ~/ff6-test/mesenh/mesenh); it must support
            MESENH_RAM=zeros (RAM cleared at power-on), or runs differ
  MESENH_HOME  its home directory (default ~/ff6-test/home); shared, never copied
"""
import concurrent.futures as cf
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
MESENH = os.environ.get("MESENH", os.path.expanduser("~/ff6-test/mesenh/mesenh"))
HOME = os.environ.get("MESENH_HOME", os.path.expanduser("~/ff6-test/home"))
ROMS = {"release": "build/en/rom/ff6-en.sfc", "debug": "build/en/rom/ff6-en-debug.sfc"}
GOLDEN = os.path.join(ROOT, "test", "check_golden.txt")


def load_checks():
    """checks.txt: name | rom | end frame | KEY=VALUE ... | expectations ..."""
    checks = []
    for line in open(os.path.join(ROOT, "test", "checks.txt")):
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        name, rom, end, env, expect = [x.strip() for x in line.split("|")]
        envd = dict(kv.split("=", 1) for kv in env.split()) if env else {}
        checks.append(dict(name=name, rom=rom, end=int(end), env=envd, expect=expect.split()))
    return checks


def load_golden():
    g = {}
    if os.path.exists(GOLDEN):
        for line in open(GOLDEN):
            p = line.split()
            if len(p) == 3:
                g[(p[0], int(p[1]))] = p[2]
    return g


def run(check, shots):
    out = os.path.join(ROOT, "build", "check", check["name"])
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(out)
    env = dict(os.environ)
    env.update(check["env"])
    hash_frames = [int(e.split("@")[1]) for e in check["expect"] if e.startswith("hash@")]
    env["HASH"] = ",".join(str(f) for f in hash_frames)
    env["READ"] = ",".join(f"{m.group(1)}:{m.group(2)}:{len(m.group(3)) // 2}" for e in check["expect"]
                           for m in [re.match(r"ram@(\d+):(\w+)=([\w?]+)", e)] if m)
    env["END"] = str(check["end"])
    env["BOOT_OUT"] = out
    env["MESENH_RAM"] = "zeros"         # power on with cleared RAM: random RAM makes runs differ
    if shots:
        env["SHOTS"] = "1"
    # a copy of the ROM under the check's own name: the harness keeps save ram in
    # HOME/Saves/<rom name>.srm, which must start empty and not be shared between checks
    rom = os.path.join(out, "chk_%s.sfc" % check["name"])
    shutil.copy(os.path.join(ROOT, ROMS[check["rom"]]), rom)
    srm = os.path.join(HOME, "Saves", "chk_%s.srm" % check["name"])
    if os.path.exists(srm):
        os.remove(srm)
    try:
        subprocess.run([MESENH, HOME, rom, os.path.join(ROOT, "test", "check.lua"), str(check["end"] // 50 + 60)],
                       env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=check["end"] // 20 + 120)
    except subprocess.TimeoutExpired:
        pass
    if os.path.exists(srm):
        os.remove(srm)
    os.remove(rom)
    logp = os.path.join(out, "check_log.txt")
    return open(logp).read() if os.path.exists(logp) else ""


def in_rom(pc):
    bank, lo = pc >> 16, pc & 0xFFFF
    return (0xC0 <= bank <= 0xFF) or ((bank & 0x7F) < 0x40 and lo >= 0x8000)


def judge(check, log, golden, bless, new_golden):
    problems = []
    hashes = {int(m.group(1)): (m.group(2), int(m.group(3), 16))
              for m in re.finditer(r"hash (\d+) (\w+) pc (\w+)", log)}
    rams = {(int(m.group(1)), m.group(2)): m.group(3).split()
            for m in re.finditer(r"ram (\d+) (\w+): ([\w ]+)", log)}
    endm = re.search(r"end (\d+) pc (\w+)", log)
    if not endm:
        return ["did not reach the end frame (crash or timeout)"]
    for e in check["expect"]:
        if e.startswith("hash@"):
            f = int(e[5:])
            if f not in hashes:
                problems.append(f"no hash at {f}")
                continue
            h, pc = hashes[f]
            if not in_rom(pc) and "ramcode" not in check["expect"]:
                problems.append(f"frame {f}: CPU outside ROM ({pc:06X})")
            if bless:
                new_golden[(check["name"], f)] = h
            elif golden.get((check["name"], f)) != h:
                problems.append(f"frame {f}: screen {h}, expected {golden.get((check['name'], f), 'none (bless)')}")
        m = re.match(r"bank@(\d+)=(\w\w)$", e)
        if m:
            got = "%02X" % (hashes[int(m.group(1))][1] >> 16) if int(m.group(1)) in hashes else "-"
            if got != m.group(2).upper():
                problems.append(f"frame {m.group(1)}: CPU in bank {got}, expected {m.group(2)}")
        m = re.match(r"vscroll@(\d+)=([\d,]+)$", e)
        if m:
            got = re.search(rf"vscroll {m.group(1)} ([-\d,]+)", log)
            if not got or got.group(1) != m.group(2):
                problems.append(f"frame {m.group(1)}: scroll {got and got.group(1)}, expected {m.group(2)}")
        m = re.match(r"ram@(\d+):(\w+)=([\w?]+)", e)
        if m:
            f, a, want = int(m.group(1)), m.group(2).upper(), m.group(3).upper()
            got = rams.get((f, a.rjust(4, "0")))
            wb = [want[i:i + 2] for i in range(0, len(want), 2)]
            if not got or any(w != "??" and w != g for w, g in zip(wb, got)):
                problems.append(f"frame {f} ${a}: {' '.join(got or ['-'])}, expected {' '.join(wb)}")
    if not in_rom(int(endm.group(2), 16)) and "ramcode" not in check["expect"]:
        problems.append(f"end: CPU outside ROM ({endm.group(2)})")
    return problems


def main():
    args = sys.argv[1:]
    bless, shots = "--bless" in args, "--shots" in args
    jobs = 2
    if "-j" in args:
        jobs = int(args[args.index("-j") + 1])
    names = [a for a in args if not a.startswith("-") and not a.isdigit()]
    checks = [c for c in load_checks() if not names or c["name"] in names]
    for r in ROMS.values():
        if not os.path.exists(os.path.join(ROOT, r)):
            sys.exit(f"missing {r}: make ROM_VERSION=1 and make ROM_VERSION=1 DEBUG=1 first")
    golden = load_golden()
    new_golden = dict(golden)
    failed = 0
    with cf.ThreadPoolExecutor(jobs) as ex:         # few at a time: the harness is heavy
        logs = dict(zip([c["name"] for c in checks], ex.map(lambda c: run(c, shots), checks)))
    for c in checks:
        p = judge(c, logs[c["name"]], golden, bless, new_golden)
        print(f"{'PASS' if not p else 'FAIL'}  {c['name']}" + ("" if not p else "\n      " + "\n      ".join(p)))
        failed += bool(p)
    if bless:
        with open(GOLDEN, "w") as f:
            f.write("# expected screen hashes of test/checks.txt (tools/run_checks.py --bless)\n")
            for (n, fr), h in sorted(new_golden.items()):
                f.write(f"{n} {fr} {h}\n")
        print(f"blessed {GOLDEN}")
    print(f"{len(checks) - failed}/{len(checks)} passed")
    sys.exit(1 if failed and not bless else 0)


if __name__ == "__main__":
    main()
