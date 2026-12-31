#!/usr/bin/env bash
# Rebuild in an isolated project, compare decoded geometry and lighting.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || { echo 'Ext 未掛載，停止工作。' >&2; exit 1; }
root="/Volumes/Ext/agent-tmp/TougeRun"
export TMPDIR="$root/tmp"
export UV_CACHE_DIR=/Volumes/Ext/agent-tmp/cache/uv HF_HOME=/Volumes/Ext/agent-tmp/cache/huggingface
mkdir -p "$TMPDIR"
python3 -c "import shutil;u=shutil.disk_usage('/');print(round(u.used/u.total*100,1),'%')"
cd "$(dirname "$0")/../.."
source_dir="$PWD"
python="${PYTHON:-python3}"
export GODOT="${GODOT:-$source_dir/../_toolchain/godot-4.7.2/Godot.app/Contents/MacOS/Godot}"
test -x "$GODOT"
work="$(mktemp -d "$root/c1-check.XXXXXXXX")"
echo "C1 audit $work"
trap 'if [[ "$work" == "$root"/c1-check.???????? && ! -L "$work" ]]; then rm -r -- "$work"; fi' EXIT
export TMPDIR="$work" HOME="$work/home" CFFIXED_USER_HOME="$work/home" CLANG_MODULE_CACHE_PATH="$work/clang"
export VECLIB_MAXIMUM_THREADS=1 OPENBLAS_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
mkdir -p "$HOME" "$work/project" "$work/road" "$work/elevation"
cp -cR game tools project.godot "$work/project"
cd "$work/project"
py() {
    local script="$1"
    shift
    "$python" -B "tools/shuto/$script" "$@"
}
centre="$work/alignment/centre.csv"
profile="$work/elevation/profile.csv"
road="$work/road"
py alignment/test_alignment.py
py alignment/route.py "$work/alignment"
py elevation/profile_c1.py "$centre" "$profile"
py elevation/verify.py "$centre" "$profile" --report "$work/elevation/report.json"
py architecture/test_architecture.py
py architecture/build.py "$centre" "$profile" "$work/architecture"
py architecture/verify.py "$centre" "$profile" "$work/architecture"
py structures/test_structures.py
py structures/build.py "$centre" "$profile" tools/shuto/structures/data "$work/structures"
py structures/verify.py "$centre" "$profile" "$work/structures/terrain.npz" \
    --trees "$work/structures/trees.csv" --report "$work/structures/report.json"
py road/survey.py "$work" "$road" game/resources
cmp game/resources/trk18.json "$source_dir/game/resources/trk18.json"
py road/structure.py "$work" "$road"
py road/check.py "$work" "$road" game/resources/trk18.json
py guidance/build.py "$work" "$work/guidance"
py guidance/test_guidance.py "$work" "$work/guidance" -v
py guidance/audit.py "$work" "$road" "$work/guidance"
layers=(deck bores terrain woods district landmarks skyline guidance return boards)
py road/batches.py "$work" "$road" "${layers[@]}"
godot_check() {
    ./tools/godot.sh --headless --path . "$@" 2>&1 | tee "$work/godot.log"
    if grep -Eq '^(SCRIPT )?ERROR|^WARNING:|Parse Error' "$work/godot.log"; then exit 1; fi
}
# Bootstrap the font import in this disposable copy. On a clean checkout
# the editor tries to use the UI font before creating its .fontdata.
sed '/^theme\/custom_font=/d' "$source_dir/project.godot" > project.godot
godot_check --import
cp "$source_dir/project.godot" project.godot
godot_check --import
mkdir reference
for layer in "${layers[@]}"; do
    mv "game/assets/models/trk18_$layer.res" reference/
done
godot_check --script res://tools/hk/bake.gd -- trk18 "$road" "${layers[@]}"
godot_check --script res://tools/shuto/road/compare.gd -- "${layers[@]}"
bash tools/sunlight/build.sh --shuto --check
export SHUTO_REFLECTION_DIR="$work"
clang++ -O3 -std=c++17 -Wall -Wextra -Werror -pthread tools/shuto/road/reflections.cpp -o "$work/reflect"
godot_check --script res://tools/shuto/road/reflections.gd -- --check
godot_check --script res://tools/shuto/road/reflections.gd -- --check --solar
echo 'C1 offline check PASS'
