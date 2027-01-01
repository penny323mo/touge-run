#!/usr/bin/env bash
# Build the garage, the three background vehicles, or the GT trim. Without --write compare
# geometry and material assignments with the existing distributable scenes.
set -euo pipefail
program=build
packer=pack.gd
models=(coupe muscle sedan hyper pod liner tofu sprint roadster apex vector kart formula grandprix moto)
export TOUGE_TRAFFIC_ONLY=0
if [[ "${1:-}" == --traffic ]]; then
  shift
  program=commuters
  models=(traffic_a traffic_b liftback)
  export TOUGE_TRAFFIC_ONLY=1
elif [[ "${1:-}" == --concept ]]; then
  shift
  program=concept
  packer=pack_concept.gd
fi
if [[ $# -gt 1 || ( "$#" -eq 1 && "$1" != --write && "$1" != --check ) ]]; then
  echo "usage: tools/vehicles/build.sh [--traffic | --concept] [--check | --write]" >&2
  exit 2
fi
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || { echo 'Ext 未掛載，停止工作。' >&2; exit 1; }
export TMPDIR=/Volumes/Ext/agent-tmp/TougeRun/tmp
export UV_CACHE_DIR=/Volumes/Ext/agent-tmp/cache/uv
export HF_HOME=/Volumes/Ext/agent-tmp/cache/huggingface
mkdir -p "$TMPDIR"
cd "$(dirname "$0")/../.."
python3 -c "import shutil; u=shutil.disk_usage('/'); print(round(u.used/u.total*100, 1), '%')"
batch=$(mktemp -d /Volumes/Ext/agent-tmp/TougeRun/vehicles.XXXXXXXX)
trap 'rm -rf -- "$batch"' EXIT
export TMPDIR="$batch" CLANG_MODULE_CACHE_PATH="$batch/modules"
export TOUGE_MESH_DIR="$batch" TOUGE_SCENE_DIR="$batch/scenes"
mkdir -p "$TOUGE_SCENE_DIR"
"${CXX:-clang++}" -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror "tools/vehicles/$program.cpp" -o "$batch/vehicles"
"$batch/vehicles" "$batch"
target=game/assets/models/cars
if [[ "${1:-}" != --write ]]; then
  export TOUGE_CHECK_SCENES=1
else
  export TOUGE_CHECK_SCENES=0
fi
./tools/godot.sh --headless --path . --script "tools/vehicles/$packer" 2>&1 | tee "$batch/pack.log"
if grep -Eq '^(SCRIPT )?ERROR' "$batch/pack.log"; then exit 1; fi
if [[ "$program" = concept ]]; then
  if [[ "$TOUGE_CHECK_SCENES" == 1 ]]; then
    echo "GT trim matches the C++ generator."
  else
    test -s "$TOUGE_SCENE_DIR/car_concept_trim.res"
    cp "$TOUGE_SCENE_DIR/car_concept_trim.res" game/assets/models/
  fi
  exit 0
fi
if [[ "$TOUGE_CHECK_SCENES" == 1 ]]; then
  echo "${#models[@]} bodies and their shadow meshes match the C++ generator."
  exit 0
fi
files=()
for id in "${models[@]}"; do
  for suffix in .scn _shadow.res; do
    file="$TOUGE_SCENE_DIR/$id$suffix"
    test -s "$file"
    files+=("$file")
  done
done
# Only replace generated resources after every staged mesh round trips.
cp "${files[@]}" "$target/"
