#!/bin/bash
# Three drive-by stills per direction. A matching image is a guard against
# changes above the barrier. Mesh readback separately tests the hidden edge.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
test "$TMPDIR" != "" && [[ "$TMPDIR" = /Volumes/Ext/agent-tmp/TougeRun/* ]]
source=$1
dest=$2
test ! -e "$dest"
mkdir -p "$dest" "$TMPDIR/driver"
export HOME="$TMPDIR/driver" CFFIXED_USER_HOME="$TMPDIR/driver" HK_TEST_PROFILE=isolated HK_PHOTO="$dest"
sed 's/var d: float = .*$/var d: float = road.distance_at(int(s))/' \
  evidence/web/evolution-20261231/r31/recipe/views.gd > "$TMPDIR/edge.gd"
for dir in fwd rev;do
  log="$TMPDIR/$dir.log"
  "$GODOT" --windowed --no-focus --rendering-method gl_compatibility --audio-driver Dummy \
    --quit-after 680 --resolution 1584x732 --path "$source" --script "$TMPDIR/edge.gd" \
    -- TRK-17 day clear "$dir" 2285 2298 2304 >"$log" 2>&1 || { tail -12 "$log";exit 1; }
  if grep -E 'SCRIPT ERROR|ERROR:|Shader compilation' "$log"|head -14;then exit 1;fi
  grep 'CAPTURE' "$log" |tail -3
done
