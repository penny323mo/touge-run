#!/usr/bin/env bash
# Regenerate offline effects without importing C++ into the Web build.
set -euo pipefail
if [[ $# -gt 1 || ( "$#" -eq 1 && "$1" != --write && "$1" != --check ) ]]; then
  echo "usage: tools/audio/traffic/build.sh [--check | --write]" >&2
  exit 2
fi
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || { echo 'Ext 未掛載，停止工作。' >&2; exit 1; }
export TMPDIR=/Volumes/Ext/agent-tmp/TougeRun/tmp
export UV_CACHE_DIR=/Volumes/Ext/agent-tmp/cache/uv
export HF_HOME=/Volumes/Ext/agent-tmp/cache/huggingface
mkdir -p "$TMPDIR"
cd "$(dirname "$0")/../../.."
batch=$(mktemp -d /Volumes/Ext/agent-tmp/TougeRun/passage.XXXXXXXX)
trap 'rm -rf -- "$batch"' EXIT
export TMPDIR="$batch" CLANG_MODULE_CACHE_PATH="$batch/modules"
export TOUGE_PASSAGE_DIR="$batch" TOUGE_WRITE_PASSAGE=0
if [[ "${1:-}" == --write ]]; then export TOUGE_WRITE_PASSAGE=1; fi
"${CXX:-clang++}" -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror tools/audio/traffic/passage.cpp -o "$batch/passage"
"$batch/passage" "$batch"
./tools/godot.sh --headless --path . --script tools/audio/traffic/pack.gd 2>&1 | tee "$batch/pack.log"
if grep -Eq '^(SCRIPT )?ERROR' "$batch/pack.log"; then exit 1; fi
if [[ "$TOUGE_WRITE_PASSAGE" == 1 ]]; then
  mkdir -p game/assets/audio/traffic
  cp "$batch"/wake.res "$batch"/clear.res game/assets/audio/traffic/
fi
