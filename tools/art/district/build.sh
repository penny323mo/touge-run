#!/usr/bin/env bash
# Rebuild original architectural geometry. No third-party models or runtime compiler.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || { echo 'Ext 未掛載，停止工作。' >&2; exit 1; }
export TMPDIR=/Volumes/Ext/agent-tmp/TougeRun/tmp
export UV_CACHE_DIR=/Volumes/Ext/agent-tmp/cache/uv HF_HOME=/Volumes/Ext/agent-tmp/cache/huggingface
mkdir -p "$TMPDIR"
cd "$(dirname "$0")/../../.."
case "${1:---check}" in
  --write) export DISTRICT_WRITE=1 ;;
  --check) export DISTRICT_WRITE=0 ;;
  *) echo 'Expected --check or --write' >&2; exit 2 ;;
esac
work=$(mktemp -d /Volumes/Ext/agent-tmp/TougeRun/district.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
export TMPDIR="$work" DISTRICT_DATA="$work/lots.data" CLANG_MODULE_CACHE_PATH="$work/modules"
"${CXX:-clang++}" -std=c++17 -ffp-contract=off -O2 -Wall -Wextra -Wpedantic -Werror tools/art/district/district.cpp -o "$work/forms"
"$work/forms" "$DISTRICT_DATA" "$DISTRICT_DATA.port"
./tools/godot.sh --headless --path . --script tools/art/district/pack.gd 2>&1 |tee "$work/log"
grep -q '^PASS district' "$work/log"
if grep -Eq '^(SCRIPT )?ERROR' "$work/log"; then exit 1; fi
shasum -a 256 game/assets/models/{city_forms,harbour}.res
