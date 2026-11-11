#!/usr/bin/env bash
# Resolves the pinned Godot 4.7.2 binary. Override with GODOT=/path/to/Godot.
set -euo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$HERE/../_toolchain/godot-4.7.2/Godot.app/Contents/MacOS/Godot}"
if [[ ! -x "$GODOT" ]]; then echo "Godot binary not found: $GODOT" >&2; exit 2; fi
VER="$("$GODOT" --version)"
if [[ "$VER" != 4.7.2.stable.* ]]; then echo "Expected Godot 4.7.2.stable, got $VER" >&2; exit 3; fi
exec "$GODOT" "$@"
