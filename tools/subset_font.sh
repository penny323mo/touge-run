#!/usr/bin/env bash
# Builds the bundled UI font: Noto Sans TC (SIL OFL 1.1) cut down to ASCII + every CJK character and
# full-width punctuation mark used in loc.gd, car_catalog.gd and track_builder.gd (shop signs), at a fixed semi-bold weight.
# Needs ../_toolchain/pyenv (python venv with fonttools) and ../_toolchain/assets_src/fonts/NotoSansTC-wght.ttf.
set -euo pipefail
cd "$(dirname "$0")/.."
PY=../_toolchain/pyenv/bin/python
SRC=../_toolchain/assets_src/fonts/NotoSansTC-wght.ttf
OUT=game/assets/fonts/ui_tc.ttf
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
"$PY" - "$TMP/chars.txt" <<'PY'
import sys
text = open('game/scripts/ui/loc.gd', encoding='utf-8').read() + open('game/scripts/physics/car_catalog.gd', encoding='utf-8').read() + open('game/scripts/core/track_builder.gd', encoding='utf-8').read()
chars = {chr(c) for c in range(0x20, 0x7F)} | {c for c in text if ord(c) > 0x2000} | set('°×·…—“”‘’')
open(sys.argv[1], 'w', encoding='utf-8').write(''.join(sorted(chars)))
print('characters:', len(chars))
PY
"$PY" -m fontTools.varLib.instancer "$SRC" wght=600 -o "$TMP/w600.ttf" -q
"$PY" -m fontTools.subset "$TMP/w600.ttf" --text-file="$TMP/chars.txt" --output-file="$OUT" --layout-features='*' --no-hinting
ls -la "$OUT"
