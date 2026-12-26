#!/usr/bin/env bash
# Rebuild the city-only print atlas on macOS. No external fonts or images.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || { echo 'Ext 未掛載，停止工作。' >&2; exit 1; }
export TMPDIR=/Volumes/Ext/agent-tmp/TougeRun/tmp
mkdir -p "$TMPDIR"
cd "$(dirname "$0")/../../.."
case "${1:---check}" in
  --check|--write) ;;
  *) echo "Usage: $0 [--check|--write]" >&2; exit 2 ;;
esac
work="$(mktemp -d /Volumes/Ext/agent-tmp/TougeRun/city-print.XXXXXXXX)"
trap 'rm -rf -- "$work"' EXIT
export TMPDIR="$work" CLANG_MODULE_CACHE_PATH="$work/modules"
src=game/scripts/ui/loc.gd
file=game/assets/textures/city_roadside.png
python3 -B - "$src" > "$work/labels" <<'PY'
from pathlib import Path
import re,sys
table=Path(sys.argv[1]).read_text(encoding='utf8').split('const AD_BOARDS: Array = [',1)[1].split('\n]',1)[0]
pairs=re.findall(r'^\s*\["([^"]+)", "([^"]+)", Color\(',table,re.MULTILINE)
if len(pairs)!=8: raise SystemExit('Expected the eight city designs')
for brand,detail in pairs:print(brand,detail,sep='\n')
PY
"${CXX:-clang++}" -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror tools/art/city/boards.cpp \
  -framework CoreText -framework CoreGraphics -framework ImageIO -framework CoreFoundation -o "$work/boards"
"$work/boards" game/assets/fonts/ui_tc.ttf "$work/labels" "$work/atlas.png"
if [[ "${1:---check}" == --write ]]; then cp "$work/atlas.png" "$file"; fi
cmp "$file" "$work/atlas.png"
shasum -a 256 "$file"
