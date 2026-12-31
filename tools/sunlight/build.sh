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
mode=""
guia=0
hk=0
tokyo=0
for arg in "$@"; do
  case "$arg" in
    --guia) guia=1 ;;
    --hong-kong) hk=1 ;;
    --shuto) tokyo=1 ;;
    --check|--write)
      if [[ -n "$mode" && "$mode" != "$arg" ]]; then
        echo "Choose --check or --write" >&2
        exit 2
      fi
      mode="$arg" ;;
    *) echo "Usage: tools/sunlight/build.sh [--guia|--hong-kong|--shuto] [--check|--write]" >&2; exit 2 ;;
  esac
done
if (( guia + hk + tokyo > 1 )); then echo "Select one region" >&2; exit 2; fi
batch=$(mktemp -d /Volumes/Ext/agent-tmp/TougeRun/sunlight.XXXXXXXX)
trap 'rm -rf -- "$batch"' EXIT
export TMPDIR="$batch" TOUGE_SUN_STAGE="$batch" CLANG_MODULE_CACHE_PATH="$batch/modules"
export TOUGE_SUN_CHECK=1
if [[ "$mode" == --write ]]; then export TOUGE_SUN_CHECK=0; fi
"${CXX:-clang++}" -std=c++17 -O3 -ffp-contract=off -Wall -Wextra -Wpedantic -Werror tools/sunlight/project.cpp -o "$batch/project"
args=(--headless --path . --script tools/sunlight/bake.gd)
if [[ "$guia" == 1 ]]; then args+=(-- --guia); fi
if [[ "$hk" == 1 ]]; then args+=(-- --hong-kong); fi
if [[ "$tokyo" == 1 ]]; then args+=(-- --shuto); fi
sunlight_stage() {
  TOUGE_SUN_MODE="$1" ./tools/godot.sh "${args[@]}" 2>&1 | tee "$batch/$1.log"
  if grep -Eq '^(SCRIPT )?ERROR' "$batch/$1.log"; then exit 1; fi
}
sunlight_stage export
keys=()
for f in "$batch"/trk*.course; do keys+=("$(basename "$f" .course)"); done
if [[ "$guia" == 1 && "${keys[*]}" != trk15 ]]; then echo "Missing Guia geometry" >&2; exit 1; fi
if [[ "$hk" == 1 && "${keys[*]}" != "trk16 trk17" ]]; then echo "Missing Hong Kong geometry" >&2; exit 1; fi
if [[ "$tokyo" == 1 && "${keys[*]}" != trk18 ]]; then echo "Missing Shuto geometry" >&2; exit 1; fi
"$batch/project" "$batch" "${keys[@]}"
sunlight_stage pack
if [[ "$TOUGE_SUN_CHECK" == 0 ]]; then
  for file in "$batch"/trk*_sun_*.res; do
    if [[ -f "$file" ]]; then cp "$file" game/assets/models/; fi
  done
fi
