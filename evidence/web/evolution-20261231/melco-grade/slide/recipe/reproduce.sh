#!/bin/bash
# From a Godot-imported checkout, run using a disposable profile on the external volume.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || { echo 'Ext 未掛載，停止工作。' >&2; exit 1; }
test -n "$TMPDIR" && [[ "$TMPDIR" = /Volumes/Ext/agent-tmp/TougeRun/* ]]
printf 'Internal disk: '
python3 -c "import shutil; u=shutil.disk_usage('/'); print(round(u.used/u.total*100, 1), '%')"
test -n "$GODOT" && test -x "$GODOT"
test -f project.godot && test -f .godot/global_script_class_cache.cfg
test -f tests/integration/drive_melco.gd
recipe="$(cd "$(dirname "$0")" && pwd -P)"
MELCO_WORK_ROOT="${MELCO_WORK_ROOT:-$TMPDIR}"
scratch="$(cd "$MELCO_WORK_ROOT" && pwd -P)"
[[ "$scratch/" == /Volumes/Ext/agent-tmp/TougeRun/* ]] || exit 1
work="$(mktemp -d "$scratch/melco-slide.XXXXXXXX")"
echo "Evidence directory $work"
export GUIA_TEST_PROFILE=isolated
function drive_case {
    local tag="$1" plan="$2"
    shift 2
    export TMPDIR="$work/$tag/tmp" HOME="$work/$tag/home" CFFIXED_USER_HOME="$work/$tag/home"
    export MELCO_PROOF="$work/$tag" MELCO_PLAN="$recipe/$plan.json"
    mkdir -p "$TMPDIR" "$HOME"
    "$GODOT" "$@" --audio-driver Dummy --fixed-fps 60 --path "$PWD" --script "$recipe/slide.gd" >"$work/$tag.log" 2>&1
    if grep -E '^ERROR|^SCRIPT ERROR|^WARNING|^FAIL ' "$work/$tag.log"; then exit 1; fi
    grep '^COMPLETE ' "$work/$tag.log"
}
export MELCO_CAMERA=0
drive_case one accept --headless
drive_case two accept --headless
python3 -B "$recipe/verify.py" "$work/one" "$work/two" >"$work/measurements.json"
if [[ "$#" -gt 0 && "$1" == pictures ]]; then
    export MELCO_CAMERA=1
    drive_case pictures captures --windowed --no-focus --resolution 1280x720 --rendering-method gl_compatibility
fi
echo "Verified two deterministic 12-case replays in $work"
