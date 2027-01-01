#!/usr/bin/env bash
# Reproducible Web export + build manifest (Master Plan §15, AC-013).
# Usage: tools/build_web.sh [release|debug]
set -euo pipefail
cd "$(dirname "$0")/.."
MODE="${1:-release}"
OUT="build/web"
COMMIT="$(git rev-parse --verify -q HEAD || echo uncommitted)"
TRACKED=0
UNTRACKED=0
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  TRACKED=$(git status --porcelain --untracked-files=no | wc -l | tr -d ' ')
  # Export includes new resources. Exclude evidence and other non-build directories,
  # but include the Web shell and tooling that produce the final static files.
  UNTRACKED=$(git ls-files --others --exclude-standard -- . ':!evidence' ':!docs' ':!tests' ':!licenses' | wc -l | tr -d ' ')
fi
DIRTY=false
if [[ "$COMMIT" == uncommitted || "$TRACKED" != 0 || "$UNTRACKED" != 0 ]]; then DIRTY=true; fi
BUILT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
GODOT_VER="$(./tools/godot.sh --version)"
if [[ "$MODE" == release ]]; then
  python3 -B tools/webgl/verify.py
fi
BUILD_ID="${VERSION}+${COMMIT:0:8}"
if [[ "$DIRTY" == true ]]; then BUILD_ID+=".dirty"; fi
TAG="g_${COMMIT:0:8}_$(python3 -c 'import time; print(time.time_ns())')"
PACK_DIR="packs/$TAG"

mkdir -p game/resources/settings
cat > game/resources/settings/build_info.gen.json <<JSON
{"version":"$VERSION","commit":"$COMMIT","dirty":$DIRTY,"build_id":"$BUILD_ID","built_utc":"$BUILT","mode":"$MODE","pack_dir":"$PACK_DIR/"}
JSON

# Engine/data files get a unique name per build (g_<commit>_<time>.*) so they can be cached as
# immutable without ever mixing versions; index.html (no-cache) is the only stable entry point.
rm -rf "$OUT" && mkdir -p "$OUT"
# Keep all sibling exports (including their generated textures) out of the
# resource scan. The Web preset exports every imported resource.
touch build/.gdignore
./tools/godot.sh --headless --path . --import > /dev/null 2>&1
./tools/godot.sh --headless --path . "--export-$MODE" "Web" "$OUT/$TAG.html" > build/export.log 2>&1 || { cat build/export.log >&2; exit 1; }
grep -E "ERROR|WARNING|error" build/export.log || true
[[ -f "$OUT/$TAG.wasm" && -f "$OUT/$TAG.pck" ]] || { echo "EXPORT FAILED (see build/export.log)"; exit 1; }
if [[ "$MODE" == release ]]; then
  python3 -B tools/webgl/verify.py --exported "$OUT/$TAG"
fi
mv "$OUT/$TAG.html" "$OUT/index.html"
# On-demand content (game/scripts/core/content_packs.gd): course bakes and car bodies leave the base
# pack; TRK-01 and the TRK-02 trees stay. Packs go to packs/<TAG>/ so a new build never reuses old ones.
BEFORE=$(stat -f%z "$OUT/$TAG.pck")
python3 tools/split_pck.py "$OUT/$TAG.pck" "$OUT/$PACK_DIR" trk01
AFTER=$(stat -f%z "$OUT/$TAG.pck")
# the HTML shell's progress bar reads the pack size from its config
sed -i '' "s/\"$TAG.pck\":$BEFORE/\"$TAG.pck\":$AFTER/" "$OUT/index.html"
grep -q "\"$TAG.pck\":$AFTER" "$OUT/index.html" || echo "WARNING: pck size in index.html not updated"
python3 tools/prepare_web.py "$OUT" "$TAG"
cp web/touge_shell.css web/touge_shell.js web/guia.json "$OUT/"
cat web/CREDITS.txt licenses/godot/LICENSE.txt licenses/godot/COPYRIGHT.txt > "$OUT/CREDITS.txt"
# Record an immutable game-only receipt first. After a capture, run
# tools/package_comparison.py --game build/web <approved-gallery> <new-output>.
# A later build must never inherit the previous render's photographs.
# Tabs opened before pack versioning still request /packs/<name>.
sed "s|__TOUGE_PACK_DIR__|$PACK_DIR|g" web/vercel.json > "$OUT/vercel.json"

# Manifest: per-file sha256 + aggregate sha256 over the sorted "hash  path" list.
( cd "$OUT" && find . -type f ! -name BUILD_MANIFEST.json ! -name SHA256SUMS | sed 's|^\./||' | LC_ALL=C sort | xargs shasum -a 256 > SHA256SUMS )
AGG="$(shasum -a 256 "$OUT/SHA256SUMS" | cut -d' ' -f1)"
python3 - "$OUT" "$AGG" "$COMMIT" "$TRACKED" "$UNTRACKED" "$BUILD_ID" "$BUILT" "$GODOT_VER" "$MODE" <<'PY'
import json, os, sys
out, agg, commit, tracked, untracked, bid, built, gv, mode = sys.argv[1:]
files = []
for line in open(os.path.join(out, "SHA256SUMS")):
    h, p = line.strip().split("  ", 1)
    files.append({"path": p, "sha256": h, "bytes": os.path.getsize(os.path.join(out, p))})
m = {"build_id": bid, "commit": commit, "dirty_tracked_files": int(tracked), "untracked_input_files": int(untracked), "built_utc": built,
     "godot": gv, "export_mode": mode, "preset": "Web (single-thread, Compatibility/WebGL2)",
     "build_sha256": agg, "total_bytes": sum(f["bytes"] for f in files), "files": files}
json.dump(m, open(os.path.join(out, "BUILD_MANIFEST.json"), "w"), indent=2)
print(json.dumps({k: m[k] for k in ("build_id", "build_sha256", "total_bytes")}, indent=2))
PY
ls -la "$OUT"
