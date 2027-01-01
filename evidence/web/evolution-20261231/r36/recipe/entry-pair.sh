#!/usr/bin/env bash
# Run from the repository root after loading the two static sites on loopback.
# Each invocation gets a new browser profile. Finish all timed runs before readback.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
[[ "$TMPDIR" == /Volumes/Ext/agent-tmp/TougeRun/* ]] || exit 1
old="$1"; new="$2"; out="$3"
[[ "$old" == http://127.0.0.1:* && "$new" == http://127.0.0.1:* && "$old" != "$new" ]] || exit 1
[[ "$out" == /Volumes/Ext/agent-tmp/TougeRun/* && ! -e "$out" ]] || exit 1
mkdir -p "$out/profiles"
exec >"$out/run.log" 2>&1
trap 'echo $? > "$out/status"' EXIT
for letter in a b;do
 url="$old"
 if [[ "$letter" == b ]];then url="$new";fi
 curl -fsS "$url"BUILD_MANIFEST.json >"$out/$letter.json"
done
for pass in time capture;do
  order=(a1 b1 b2 a2)
  if [[ "$pass" == capture ]];then order=(a1 b1);fi
  for action in menu-gt direct-gt;do
    for engine in webkit chromium;do
      for side in "${order[@]}";do
        url="$old"
        if [[ "$side" == b* ]];then url="$new";fi
        dest="$out/$pass/$side"
        tmp="$out/profiles/$pass-$side-$action-$engine"
        mkdir -p "$tmp" "$dest"
        echo "BEGIN $pass $side $action $engine $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
        TMPDIR="$tmp" CFFIXED_USER_HOME="$tmp" node tests/e2e/evolution/garage-entry.cjs "$url" "$dest" "$engine" "$action" "$pass"
        echo "END $pass $side $action $engine $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
      done
    done
  done
done
