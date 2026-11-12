#!/usr/bin/env bash
# Repeatable deploy check: every file of the local build (build/web/BUILD_MANIFEST.json) must be served
# by the given site with identical bytes, and index.html must not be cached. Read-only (HTTP GET).
#   tools/smoke_prod.sh [base-url]        default: https://touge-run-five.vercel.app
set -uo pipefail
cd "$(dirname "$0")/.."
BASE="${1:-https://touge-run-five.vercel.app}"
MAN=build/web/BUILD_MANIFEST.json
[[ -f "$MAN" ]] || { echo "no build manifest: run tools/build_web.sh release first"; exit 1; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
FAIL=0; N=0
while IFS=$'\t' read -r path sha; do
  N=$((N+1))
  code=$(curl -s -o "$TMP/f" -w '%{http_code}' "$BASE/$path")
  got=$(shasum -a 256 "$TMP/f" | cut -d' ' -f1)
  if [[ "$code" != "200" || "$got" != "$sha" ]]; then echo "FAIL  $path  http=$code sha_match=$([[ "$got" == "$sha" ]] && echo yes || echo no)"; FAIL=$((FAIL+1)); fi
done < <(python3 -c "
import json
for f in json.load(open('$MAN'))['files']:
    if f['path'] != 'vercel.json': print(f['path'] + '\t' + f['sha256'])   # hosting config, not a served file")
CC=$(curl -sI "$BASE/" | tr -d '\r' | awk -F': ' 'tolower($1)=="cache-control"{print $2}')
case "$CC" in *no-cache*|*no-store*|*max-age=0*) ;; *) echo "FAIL  index.html cache-control: '$CC'"; FAIL=$((FAIL+1));; esac
BID=$(python3 -c "import json; print(json.load(open('$MAN'))['build_id'])")
echo "smoke $BASE  build $BID  files $N  failures $FAIL  index cache-control: $CC"
exit $(( FAIL > 0 ))
