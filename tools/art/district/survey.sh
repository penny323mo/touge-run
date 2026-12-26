#!/usr/bin/env bash
# Regenerate after changes to the races, lots, vegetation or sun positions.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || { echo 'Ext 未掛載，停止工作。' >&2; exit 1; }
export TMPDIR=/Volumes/Ext/agent-tmp/TougeRun/tmp
export UV_CACHE_DIR=/Volumes/Ext/agent-tmp/cache/uv HF_HOME=/Volumes/Ext/agent-tmp/cache/huggingface
mkdir -p "$TMPDIR"
cd "$(dirname "$0")/../../.."
case "${1:---check}" in
  --write) export STREET_CHECK=0 ;;
  --check) export STREET_CHECK=1 ;;
  *) echo 'Expected --check or --write' >&2; exit 2 ;;
esac
python3 -c "import shutil;u=shutil.disk_usage('/');print(round(u.used/u.total*100,1),'%')"
work=$(mktemp -d /Volumes/Ext/agent-tmp/TougeRun/survey.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
export TMPDIR="$work" STREET_STAGE="$work" CLANG_MODULE_CACHE_PATH="$work/modules"
"${CXX:-clang++}" -std=c++17 -O3 -ffp-contract=off -Wall -Wextra -Wpedantic -Werror tools/art/district/survey.cpp -o "$work/survey"
run_stage() {
  STREET_PACK="$1" ./tools/godot.sh --headless --path . --script tools/art/district/survey.gd 2>&1 | tee "$work/pack.log"
  if grep -Eq '^(SCRIPT )?ERROR' "$work/pack.log"; then exit 1; fi
}
run_stage 0
for f in "$work"/*.site;do "$work/survey" "${f%.site}";done
run_stage 1
if [[ "$STREET_CHECK" == 0 ]];then cp "$work"/*_street.res game/assets/models/;fi
du -ch game/assets/models/*_street.res | tail -4
