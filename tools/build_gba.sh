#!/bin/bash
# tools/build_gba.sh <ff6 advance.gba> : run every generator that reads the user's Advance ROM, in order.
#
# Needs: the vanilla ROM vanilla/ff3us-1.1.sfc and `make rip` already run.
# Writes only untracked files (assets/data, assets/gfx, assets/text_gba, assets/achievements,
# build/p0). Never commit them. Afterwards: make ROM_VERSION=1
set -e
GBA=$(readlink -f "$1"); [ -f "$GBA" ] || { echo "usage: tools/build_gba.sh <ff6 advance.gba>"; exit 1; }
cd "$(dirname "$0")/.."
ROOT=$(pwd)
SNES=vanilla/ff3us-1.1.sfc
step() { echo "== $*"; "$@"; }

# the repository keeps assets/text label-only; `make rip` fills a text file only if it is missing.
# Never commit the filled files (tools/clean_text.py or `git checkout assets/text` empties them).
if [ "$(wc -l < assets/text/dlg.en.txt)" -lt 5000 ]; then
  echo "== extracting the vanilla text (make rip)"
  git checkout -q -- assets/text
  rm -f build/*/assets/text/*.bin      # rip skips a list whose build file exists
  make rip > /dev/null
fi

# reference build of the untouched `main` branch: the event disassembler aligns Advance's
# event script with the SNES one using its ROM, symbols and sources
export FF6_MAIN=${FF6_MAIN:-$ROOT/build/ref_main}
if [ ! -f "$FF6_MAIN/build/en/rom/ff6-en.sfc" ]; then
  echo "== building the reference build of main in $FF6_MAIN"
  # a clone made with -b advance has no local main: use the remote one then
  MAIN_REF=main
  git rev-parse -q --verify main > /dev/null || MAIN_REF=origin/main
  [ -d "$FF6_MAIN" ] || git worktree add --detach "$FF6_MAIN" "$MAIN_REF"
  mkdir -p "$FF6_MAIN/vanilla"
  cp vanilla/*.sfc "$FF6_MAIN/vanilla/"
  # main's own "make rip" fetches the newest romtools (setup: --remote), which no longer
  # builds main: check out the pinned one and keep make from running setup (-o)
  (cd "$FF6_MAIN" && git submodule update -q --init --recursive --force \
     && make -o setup rip > rip.log 2>&1 && make > make.log 2>&1)
fi

# the GBA dialogue as text, read by the event disassembler
mkdir -p build/p0
python3 -I tools/gba_text.py "$GBA" 0 3261 > build/p0/gba_dlg_all.txt

step python3 -I tools/gba_new_data.py $SNES "$GBA"     # item/monster tables, AI, patch list
step python3 -I tools/gba_monster_gfx.py $SNES "$GBA"
step python3 -I tools/gen_advance_maps.py "$GBA"        # also runs gen_advance_events
step python3 -I tools/gba_menu_font.py "$GBA"           # menu_font.bin: read by the next three tools
step python3 -I tools/gba_dlg_font.py "$GBA"            # widths and glyphs: the text import wraps with them
step python3 -I tools/gba_text_import.py "$GBA"
step python3 -I tools/gba_summon_anim.py $SNES "$GBA"
step python3 -I tools/gba_best_gfx.py "$GBA"
step python3 -I tools/gba_portraits.py "$GBA"
step python3 -I tools/gen_achievements.py
step python3 -I tools/gen_title_menu.py
step python3 -I tools/gen_title_ribbon.py
echo "build_gba: done; now run: make ROM_VERSION=1"
