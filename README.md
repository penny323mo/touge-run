# Touge Run（山道疾走）

[Play Touge Run on GitHub Pages](https://penny323mo.github.io/touge-run/) · [澳門東望洋](https://penny323mo.github.io/touge-run/?lang=zh&track=TRK-15&car=gt)

Original 3D mountain-road arcade/simcade racer for iPhone Safari (landscape) + desktop web.
Godot 4.7.2 stable · GDScript · Compatibility renderer (WebGL 2) · single-thread Web export.

Status & evidence: `docs/STATUS.md`, `docs/TEST_MATRIX.md`, `docs/EVIDENCE_INDEX.md`.

## Commands
```bash
tools/test.sh                 # T0 import/parse + T1 unit + T2 scene integration (writes evidence/tests/<stamp>/)
tools/build_web.sh release    # Web export -> build/web + BUILD_MANIFEST.json (commit, sha256)
python3 tools/serve.py 8060   # serve build/web locally (http://localhost:8060)
```
Godot binary: `../_toolchain/godot-4.7.2/` (override with `GODOT=/path/to/Godot`). `tools/godot.sh` refuses any version other than 4.7.2.stable.

## Controls
Keyboard: W/↑ throttle · S/↓ brake/reverse · A/D/←/→ steer · Space handbrake/drift · R reset · Esc/P pause.
Touch (landscape): left = ◀ ▶ steer; right = GAS, BRAKE, DRIFT; top-right = RESET, II (pause).
