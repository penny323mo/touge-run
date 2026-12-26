#!/usr/bin/env bash
# Offline forest asset compiler. Set FIR_DIR for an existing local copy of
# the CC0 textures in source.json and rock.json. No download or compiler in the game.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || { echo 'Ext 未掛載，停止工作。' >&2; exit 1; }
export TMPDIR=/Volumes/Ext/agent-tmp/TougeRun/tmp
export UV_CACHE_DIR=/Volumes/Ext/agent-tmp/cache/uv HF_HOME=/Volumes/Ext/agent-tmp/cache/huggingface
mkdir -p "$TMPDIR" || exit 1
cd "$(dirname "$0")/../../.."
case "${1:---check}" in
  --write) export GROVE_WRITE=1 ;;
  --check) export GROVE_WRITE=0 ;;
  *) echo 'Expected --write or --check' >&2; exit 2 ;;
esac
python3 -c "import shutil;u=shutil.disk_usage('/');print(round(u.used/u.total*100,1),'%')"
work=$(mktemp -d /Volumes/Ext/agent-tmp/TougeRun/grove.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
export TMPDIR="$work" GROVE_STAGE="$work" CLANG_MODULE_CACHE_PATH="$work/modules"
python3 -B - <<'PY'
from pathlib import Path
import hashlib, json, os, subprocess
d=Path(os.environ['GROVE_STAGE'])
textures=json.loads(Path('tools/art/grove/source.json').read_text())['files']
textures+=json.loads(Path('tools/art/grove/rock.json').read_text())
for item in textures:
    url=item['url']
    if not url.startswith(('https://dl.polyhaven.org/file/ph-assets/Models/','https://dl.polyhaven.org/file/ph-assets/Textures/')):
        raise SystemExit('unrecognised texture URL')
    target=d/Path(url).name
    if os.getenv('FIR_DIR'):
        target.write_bytes((Path(os.environ['FIR_DIR'])/target.name).read_bytes())
    else:
        subprocess.run(['curl','-fsSL','--max-time','120','--retry','1',url,'-o',str(target)],check=True)
    if target.stat().st_size!=item['size'] or hashlib.sha256(target.read_bytes()).hexdigest()!=item['sha256']:
        raise SystemExit('texture verification failed for '+target.name)
PY
run_stage() {
  GROVE_PACK="$1" ./tools/godot.sh --headless --path . --script tools/art/grove/pack.gd 2>&1 |tee "$work/log"
  if grep -Eq '^(SCRIPT )?ERROR' "$work/log";then exit 1;fi
}
run_stage 0
"${CXX:-clang++}" -std=c++17 -O3 -Wall -Wextra -Werror -Wpedantic -ffp-contract=off tools/art/grove/stand.cpp -o "$work/stand"
"$work/stand" "$work"
run_stage 1
wc -c game/assets/models/grove.res game/assets/textures/crags.res
