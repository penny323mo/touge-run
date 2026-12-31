#!/usr/bin/env bash
# Apple WebKit, from the repository root. Compare the same physical route and
# the same car in opposite release order. Do not record or run other tests.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
[[ "$TMPDIR" == /Volumes/Ext/agent-tmp/TougeRun/* ]] || exit 1
old=$1 new=$2 out=$3
test ! -e "$out"
r33=evidence/web/evolution-20261231/r33
r32=evidence/web/evolution-20261231/r32
curl -fsS "$old"BUILD_MANIFEST.json | cmp "$r32/pages/manifest.json" -
curl -fsS "$new"BUILD_MANIFEST.json | cmp "$r33/pages/manifest.json" -
export REPLAY_CAR=gt LAP_DEVICE=webkit
for label in a1 b1 b2 a2; do
    url=$old
    if [[ "$label" == b* ]]; then url=$new; fi
    printf '%s ' "$label"
    date -u
    bash "$r33/recipe/web_lap.sh" "$url" "$out/$label" shutoRev
done
date -u
