#!/usr/bin/env bash
# Offline only. Pass HEIGHT_TIF and ELEVATION_PY for a local, fully offline
# rebuild. ELEVATION_PY requires numpy, tifffile and imagecodecs.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || { echo 'Ext 未掛載，停止工作。' >&2; exit 1; }
export TMPDIR=/Volumes/Ext/agent-tmp/TougeRun/tmp
export UV_CACHE_DIR=/Volumes/Ext/agent-tmp/cache/uv HF_HOME=/Volumes/Ext/agent-tmp/cache/huggingface
mkdir -p "$TMPDIR"
cd "$(dirname "$0")/../../.."
case "${1:---check}" in
  --write) export RELIEF_WRITE=1 ;;
  --check) export RELIEF_WRITE=0 ;;
  *) echo 'Expected --write or --check' >&2; exit 2 ;;
esac
python3 -c "import shutil;u=shutil.disk_usage('/');print(round(u.used/u.total*100,1),'%')"
work=$(mktemp -d /Volumes/Ext/agent-tmp/TougeRun/relief.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
export TMPDIR="$work" RELIEF_INPUT="$work/heights" CLANG_MODULE_CACHE_PATH="$work/modules"
if [ -n "${ELEVATION_PY:-}" ]; then
  run=("$ELEVATION_PY" -B)
else
  run=(uv run --no-project --with numpy --with tifffile --with imagecodecs python -B)
fi
"${run[@]}" - <<'PY'
from pathlib import Path
import hashlib,json,os,subprocess
import tifffile
d=Path(os.environ["TMPDIR"])
source=json.loads(Path("tools/art/relief/source.json").read_text())
p=Path(os.environ.get("HEIGHT_TIF",d/"source.tif"))
if not os.environ.get("HEIGHT_TIF"):
    assert source["source"].startswith("https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/")
    subprocess.run(["curl","-fsSL","--retry","1","--max-time","180",source["source"],"-o",str(p)],check=True)
if hashlib.sha256(p.read_bytes()).hexdigest()!=source["sha256"]:
    raise SystemExit("Expected 20250813 n49w122. Set HEIGHT_TIF to a verified local copy.")
values=tifffile.imread(p,maxworkers=2)
assert values.shape==(3612,3612) and values.dtype=="float32"
values.tofile(d/"source.f32")
PY
"${CXX:-clang++}" -std=c++17 -Wall -Wextra -Wpedantic -Werror -O3 -ffp-contract=off tools/art/relief/sample.cpp -o "$work/sample"
"$work/sample" "$work/source.f32" "$RELIEF_INPUT"
./tools/godot.sh --headless --path . --script tools/art/relief/pack.gd 2>&1 |tee "$work/log"
grep -q '^PASS all elevation' "$work/log"
if grep -Eq '^(SCRIPT )?ERROR' "$work/log"; then exit 1;fi
wc -c game/assets/models/hinterland.res
