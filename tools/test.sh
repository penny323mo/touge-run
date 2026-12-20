#!/usr/bin/env bash
# T0 (parse/import) + T1 (unit) + T2 (scene integration). Writes evidence JSON under evidence/<stamp>/.
set -uo pipefail
cd "$(dirname "$0")/.."
STAMP="${STAMP:-$(date -u +%Y%m%dT%H%M%SZ)}"
OUT="evidence/tests/$STAMP"; mkdir -p "$OUT"
./tools/godot.sh --headless --path . --import > "$OUT/t0_import.log" 2>&1
T0=$?
ERROR_LINE='^ERROR:|SCRIPT ERROR|Parse Error'
# On the first import Godot starts the project theme before importing its font.
# Only retry that specific bootstrap diagnostic. The verification import must be clean.
if [[ $T0 == 0 ]] && grep -Fq "Error loading custom project font 'res://game/assets/fonts/ui_tc.ttf'" "$OUT/t0_import.log"; then
  FONT_ERRORS="^ERROR: (Cannot open file|Failed loading resource:|Error loading custom project font) '?res://(\.godot/imported/ui_tc\.ttf-[[:xdigit:]]+\.fontdata|game/assets/fonts/ui_tc\.ttf)'?\.?$"
  if [[ -z "$(grep -E "$ERROR_LINE" "$OUT/t0_import.log" | grep -Ev "$FONT_ERRORS")" ]]; then
    mv "$OUT/t0_import.log" "$OUT/t0_bootstrap.log"
    ./tools/godot.sh --headless --path . --import > "$OUT/t0_import.log" 2>&1
    T0=$?
  fi
fi
if [[ $T0 != 0 ]] || grep -Eq "$ERROR_LINE" "$OUT/t0_import.log"; then
  echo "T0 FAIL (see $OUT/t0_import.log)"
  exit 1
fi
echo "T0 PASS: import/parse clean"
TOUGE_TEST_JSON="$PWD/$OUT/t1_unit.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/run_unit.gd 2>&1 | tee "$OUT/t1_unit.log" | grep -vE '^\s*$|^Godot Engine'
T1=${PIPESTATUS[0]}
if grep -Eq "$ERROR_LINE" "$OUT/t1_unit.log"; then T1=1; fi
TOUGE_TEST_JSON="$PWD/$OUT/t2_scene.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_scene_tests.gd 2>&1 | tee "$OUT/t2_scene.log" | grep -vE '^\s*$|^Godot Engine'
T2=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_track.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_track_tests.gd 2>&1 | tee "$OUT/t2_track.log" | grep -vE '^\s*$|^Godot Engine'
T2B=${PIPESTATUS[0]}
git rev-parse HEAD > "$OUT/commit.txt" 2>/dev/null || echo "no-commit" > "$OUT/commit.txt"
git status --porcelain > "$OUT/worktree_dirty.txt" 2>/dev/null || true
TOUGE_TEST_JSON="$PWD/$OUT/t2_race.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_race_flow.gd 2>&1 | tee "$OUT/t2_race.log" | grep -vE '^\s*$|^Godot Engine'
T2C=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_versus.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_versus.gd 2>&1 | tee "$OUT/t2_versus.log" | grep -vE '^\s*$|^Godot Engine'
T2D=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_easy.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_easy_mode.gd 2>&1 | tee "$OUT/t2_easy.log" | grep -vE '^\s*$|^Godot Engine'
T2E=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_traffic.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_traffic.gd 2>&1 | tee "$OUT/t2_traffic.log" "$OUT/t2_chase.log" "$OUT/t2_lead.log" "$OUT/t2_rally.log" "$OUT/t2_menu.log" | grep -vE '^\s*$|^Godot Engine'
T2F=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_chase.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_chase.gd 2>&1 | tee "$OUT/t2_chase.log" "$OUT/t2_lead.log" "$OUT/t2_rally.log" "$OUT/t2_menu.log" | grep -vE '^\s*$|^Godot Engine'
T2G=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_lead.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_lead.gd 2>&1 | tee "$OUT/t2_lead.log" "$OUT/t2_rally.log" "$OUT/t2_menu.log" | grep -vE '^\s*$|^Godot Engine'
T2H=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_rally.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_rally.gd 2>&1 | tee "$OUT/t2_rally.log" "$OUT/t2_menu.log" | grep -vE '^\s*$|^Godot Engine'
T2I=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_menu.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_menu.gd 2>&1 | tee "$OUT/t2_menu.log" | grep -vE '^\s*$|^Godot Engine'
T2J=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_drift.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_drift.gd 2>&1 | tee "$OUT/t2_drift.log" | grep -vE '^\s*$|^Godot Engine'
T2K=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_online.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_online.gd 2>&1 | tee "$OUT/t2_online.log" | grep -vE '^\s*$|^Godot Engine'
T2L=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_series.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_series.gd 2>&1 | tee "$OUT/t2_series.log" | grep -vE '^\s*$|^Godot Engine'
T2M=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_rail.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_rail.gd 2>&1 | tee "$OUT/t2_rail.log" | grep -vE '^\s*$|^Godot Engine'
T2N=${PIPESTATUS[0]}
TOUGE_TEST_JSON="$PWD/$OUT/t2_corner_exits.json" ./tools/godot.sh --headless --fixed-fps 60 --path . --script tests/integration/run_corner_exits.gd 2>&1 | tee "$OUT/t2_corner_exits.log" | grep -vE '^\s*$|^Godot Engine'
T2O=${PIPESTATUS[0]}
# Any engine ERROR line in the scene/track logs is a failure even if assertions passed.
ERRS=$(grep -c "^ERROR\|SCRIPT ERROR" "$OUT/t2_scene.log" "$OUT/t2_track.log" "$OUT/t2_race.log" "$OUT/t2_versus.log" "$OUT/t2_easy.log" "$OUT/t2_traffic.log" "$OUT/t2_chase.log" "$OUT/t2_lead.log" "$OUT/t2_rally.log" "$OUT/t2_menu.log" "$OUT/t2_drift.log" "$OUT/t2_online.log" "$OUT/t2_series.log" "$OUT/t2_rail.log" "$OUT/t2_corner_exits.log" | awk -F: '{s+=$2} END {print s+0}')
if [[ "$ERRS" != "0" ]]; then echo "ENGINE ERRORS in logs: $ERRS"; T2B=1; else echo "engine error lines in T2 logs: 0"; fi
echo "evidence: $OUT  (T0=$T0 T1=$T1 T2=$T2 T2-track=$T2B T2-race=$T2C T2-versus=$T2D T2-easy=$T2E T2-traffic=$T2F T2-chase=$T2G T2-lead=$T2H T2-rally=$T2I T2-menu=$T2J T2-drift=$T2K T2-online=$T2L T2-series=$T2M T2-rail=$T2N T2-corner-exits=$T2O)"
exit $(( T0 | T1 | T2 | T2B | T2C | T2D | T2E | T2F | T2G | T2H | T2I | T2J | T2K | T2L | T2M | T2N | T2O ))
