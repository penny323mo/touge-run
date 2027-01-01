#!/usr/bin/env bash
# Local release only. Reuse the established browser GO-to-FINISHED harness.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
test -n "${TMPDIR:-}" && test "${TMPDIR#/Volumes/Ext/agent-tmp/TougeRun/}" != "$TMPDIR"
baseline=evidence/web/evolution-20261230/r24/recipe
url=$1; dest=$2; scene=$3
test ! -e "$dest/system.csv"
mkdir -p "$dest"
clang++ -O2 -std=c++17 "$baseline/host.cpp" -o "$TMPDIR/host-tokyo"
# New routes have exactly the same telemetry. The mountain run is longer.
sed -e "s/'pod', 'liner'/'pod', 'liner', 'sprint', 'roadster', 'apex', 'vector', 'kart', 'formula', 'grandprix', 'moto'/" \
    -e "s/const tracks = {/const tracks = { shuto:['18','day','clear'],shutoWet:['18','night','rain'],shutoRev:['18','day','clear','dir=rev'],shutoDusk:['18','dusk','clear','dir=rev'],melcoRev:['15','day','clear','dir=rev'],harbour:['16','day','clear'], twisk:['17','day','clear'], harbourRev:['16','day','clear','dir=rev'], twiskRev:['17','day','clear','dir=rev'], harbourWet:['16','night','rain'], twiskWet:['17','night','rain'],/" \
    -e 's/^      race: r.race,/      reverse: r.reverse, race: r.race,/' \
    -e 's/assert.equal(d.car, car)/assert.equal(d.car, car); assert.equal(d.reverse,query.includes("dir=rev"))/' \
    -e 's/t0 > 340000/t0 > 840000/' "$baseline/laps.cjs" > "$TMPDIR/drive-tokyo.cjs"
"$TMPDIR/host-tokyo" > "$dest/system.csv" &
monitor=$!
trap 'kill "$monitor" 2>/dev/null || :; wait "$monitor" 2>/dev/null || :' EXIT
node "$TMPDIR/drive-tokyo.cjs" "$url" "$dest" "$scene"
python3 -B "$(dirname "$0")/pace.py" "$dest/$scene.json"
