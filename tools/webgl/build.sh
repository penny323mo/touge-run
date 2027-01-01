#!/usr/bin/env bash
# Rebuild the optional WebGL template in a new, empty scratch directory.
# Inputs are a pinned Godot source archive and an activated Emscripten toolchain.
set -euo pipefail
base="$(cd "$(dirname "$0")" && pwd)"
archive="$1"
out="$2"
[[ -f "$archive" && ! -e "$out" ]] || { echo "Expected source tar.gz and a new output directory" >&2; exit 1; }
[[ "$(shasum -a 256 "$archive" | cut -c1-64)" == e607e9985e1c201bc9cdc1aec8a120f0c3f53b9603f1f828e2b748534a2471ef ]]
emcc --version | grep -F '4.0.11 '
scons --version | grep -F '4.9.1'
mkdir -p "$out/source" "$out/tmp"
tar -xzf "$archive" --strip-components=1 -C "$out/source"
cd "$out/source"
export TMPDIR="$(cd ../tmp && pwd)" BUILD_NAME=touge_webgl
export EMCC_CORES=3 BINARYEN_CORES=3
patch -s -p1 < "$base/scene.patch"
[[ "$(shasum -a 256 drivers/gles3/shader_gles3.cpp | cut -c1-64)" == e07438c4a11ff84d4f79f853f8db12796ba56e30c6f438eb73d29d0a354ac1ce ]]
scons platform=web target=template_release threads=no arch=wasm32 production=yes \
    lto=thin optimize=size use_closure_compiler=yes debug_symbols=no -j4 progress=no
python3 -B "$base/verify.py" --rebuilt bin/godot.web.template_release.wasm32.nothreads.zip
