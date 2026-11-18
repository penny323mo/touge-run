#!/usr/bin/env bash
# Reproducible Web export + build manifest (Master Plan §15, AC-013).
# Usage: tools/build_web.sh [release|debug]
set -euo pipefail
cd "$(dirname "$0")/.."
MODE="${1:-release}"
OUT="build/web"
COMMIT="$(git rev-parse --verify -q HEAD || echo uncommitted)"
DIRTY="$( (git status --porcelain 2>/dev/null || true) | (grep -v "^??" || true) | wc -l | tr -d " ")"
BUILT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
GODOT_VER="$(./tools/godot.sh --version)"
BUILD_ID="${VERSION}+${COMMIT:0:8}$([[ "$DIRTY" != "0" ]] && echo '.dirty' || true)"

cat > game/resources/settings/build_info.gen.json <<JSON
{"version":"$VERSION","commit":"$COMMIT","dirty":$([[ "$DIRTY" != "0" ]] && echo true || echo false),"build_id":"$BUILD_ID","built_utc":"$BUILT","mode":"$MODE"}
JSON

# Engine/data files get a unique name per build (g_<commit>_<time>.*) so they can be cached as
# immutable without ever mixing versions; index.html (no-cache) is the only stable entry point.
TAG="g_${COMMIT:0:8}_$(date -u +%H%M%S)"
rm -rf "$OUT" && mkdir -p "$OUT"
./tools/godot.sh --headless --path . --import > /dev/null 2>&1
./tools/godot.sh --headless --path . "--export-$MODE" "Web" "$OUT/$TAG.html" 2>&1 | tee build/export.log | grep -E "ERROR|WARNING|error" || true
[[ -f "$OUT/$TAG.wasm" && -f "$OUT/$TAG.pck" ]] || { echo "EXPORT FAILED (see build/export.log)"; exit 1; }
mv "$OUT/$TAG.html" "$OUT/index.html"
# On-demand content (game/scripts/core/content_packs.gd): course bakes and car bodies leave the base
# pack; TRK-01 (default course) and TRK-02 (rally / menu trees) stay. Packs go to packs/<TAG>/ so a new build never reuses old ones.
BEFORE=$(stat -f%z "$OUT/$TAG.pck")
# trk02 too: RallyStage (menu backdrop, endless rally) borrows its tree meshes
python3 tools/split_pck.py "$OUT/$TAG.pck" "$OUT/packs" trk01 trk02
AFTER=$(stat -f%z "$OUT/$TAG.pck")
# the HTML shell's progress bar reads the pack size from its config
sed -i '' "s/\"$TAG.pck\":$BEFORE/\"$TAG.pck\":$AFTER/" "$OUT/index.html"
grep -q "\"$TAG.pck\":$AFTER" "$OUT/index.html" || echo "WARNING: pck size in index.html not updated"
cp web/touge_shell.css web/touge_shell.js web/vercel.json web/CREDITS.txt "$OUT/"

# Manifest: per-file sha256 + aggregate sha256 over the sorted "hash  path" list.
( cd "$OUT" && find . -type f ! -name BUILD_MANIFEST.json ! -name SHA256SUMS | sed 's|^\./||' | LC_ALL=C sort | xargs shasum -a 256 > SHA256SUMS )
AGG="$(shasum -a 256 "$OUT/SHA256SUMS" | cut -d' ' -f1)"
python3 - "$OUT" "$AGG" "$COMMIT" "$DIRTY" "$BUILD_ID" "$BUILT" "$GODOT_VER" "$MODE" <<'PY'
import json, os, sys
out, agg, commit, dirty, bid, built, gv, mode = sys.argv[1:]
files = []
for line in open(os.path.join(out, "SHA256SUMS")):
    h, p = line.strip().split("  ", 1)
    files.append({"path": p, "sha256": h, "bytes": os.path.getsize(os.path.join(out, p))})
m = {"build_id": bid, "commit": commit, "dirty_tracked_files": int(dirty), "built_utc": built,
     "godot": gv, "export_mode": mode, "preset": "Web (single-thread, Compatibility/WebGL2)",
     "build_sha256": agg, "total_bytes": sum(f["bytes"] for f in files), "files": files}
json.dump(m, open(os.path.join(out, "BUILD_MANIFEST.json"), "w"), indent=2)
print(json.dumps({k: m[k] for k in ("build_id", "build_sha256", "total_bytes")}, indent=2))
PY
ls -la "$OUT"
