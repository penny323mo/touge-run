#!/usr/bin/env bash
# Regenerate after a lighting direction, canopy, skyline footprint or path change.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || { echo 'Ext 未掛載，停止工作。' >&2; exit 1; }
export TMPDIR=/Volumes/Ext/agent-tmp/TougeRun/tmp
export UV_CACHE_DIR=/Volumes/Ext/agent-tmp/cache/uv
export HF_HOME=/Volumes/Ext/agent-tmp/cache/huggingface
mkdir -p "$TMPDIR"
cd "$(dirname "$0")/../.."
python3 -c "import shutil;u=shutil.disk_usage('/');print(round(u.used/u.total*100,1),'%')"
batch=$(mktemp -d /Volumes/Ext/agent-tmp/TougeRun/sunlight.XXXXXXXX)
trap 'rm -rf -- "$batch"' EXIT
export TMPDIR="$batch" TOUGE_SUN_STAGE="$batch" CLANG_MODULE_CACHE_PATH="$batch/modules"
export TOUGE_SUN_CHECK=1
if [[ ${1:---check} == --write ]]; then export TOUGE_SUN_CHECK=0; fi
"${CXX:-clang++}" -std=c++17 -O3 -ffp-contract=off -Wall -Wextra -Wpedantic -Werror tools/sunlight/project.cpp -o "$batch/project"
sunlight_stage() {
  TOUGE_SUN_MODE="$1" ./tools/godot.sh --headless --path . --script tools/sunlight/bake.gd 2>&1 | tee "$batch/$1.log"
  if grep -Eq '^(SCRIPT )?ERROR' "$batch/$1.log"; then exit 1; fi
}
sunlight_stage export
keys=()
for f in "$batch"/trk*.course; do keys+=("$(basename "$f" .course)"); done
"$batch/project" "$batch" "${keys[@]}"
sunlight_stage pack
if [[ "$TOUGE_SUN_CHECK" == 0 ]]; then
  for file in "$batch"/trk*_sun_*.res; do
    if [[ -f "$file" ]]; then cp "$file" game/assets/models/; fi
  done
fi
