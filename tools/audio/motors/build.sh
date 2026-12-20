#!/usr/bin/env bash
set -euo pipefail
if [[ $# -gt 1 || ( "$#" -eq 1 && "$1" != --write && "$1" != --check ) ]]; then
  echo "usage: tools/audio/motors/build.sh [--check | --write]" >&2
  exit 2
fi
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || { echo 'Ext 未掛載，停止工作。' >&2; exit 1; }
export TMPDIR=/Volumes/Ext/agent-tmp/TougeRun/tmp
export UV_CACHE_DIR=/Volumes/Ext/agent-tmp/cache/uv
export HF_HOME=/Volumes/Ext/agent-tmp/cache/huggingface
mkdir -p "$TMPDIR"
cd "$(dirname "$0")/../../.."
python3 -c "import shutil; u=shutil.disk_usage('/'); print(round(u.used/u.total*100, 1), '%')"
batch=$(mktemp -d /Volumes/Ext/agent-tmp/TougeRun/engine-notes.XXXXXXXX)
trap 'rm -rf -- "$batch"' EXIT
export TMPDIR="$batch" CLANG_MODULE_CACHE_PATH="$batch/modules"
export TOUGE_MOTOR_DIR="$batch" TOUGE_CHECK_MOTORS=1
mkdir "$batch/scenes"
if [[ "${1:-}" == --write ]]; then export TOUGE_CHECK_MOTORS=0; fi
"${CXX:-clang++}" -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror tools/audio/motors/notes.cpp -o "$batch/notes"
"$batch/notes" "$batch"
./tools/godot.sh --headless --path . --script tools/audio/motors/pack.gd 2>&1 | tee "$batch/pack.log"
if grep -Eq '^(SCRIPT )?ERROR' "$batch/pack.log"; then exit 1; fi
if [[ "$TOUGE_CHECK_MOTORS" == 0 ]]; then
  mkdir -p game/assets/audio/motors
  cp "$batch"/scenes/*.res game/assets/audio/motors/
fi
