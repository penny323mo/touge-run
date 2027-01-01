# Hong Kong special events

The release uses the committed track profiles, ghosts and versioned Godot resources. No network survey request, live map or Python process runs on the player's device. [Sources and limits](data/README.md) · [Field notes and tests](../../docs/specs/hong-kong/PLAYABLE.md).

## Rebuild

Use a disposable checkout with imported Godot assets. Set up the external batch as in AGENTS.md before running any command. Set WORK to a new absolute directory in that batch and PY to Python 3 with NumPy, Shapely 2 and fontTools. Set GODOT to the verified project binary. H and T point to the original Harbour and Twisk survey directories, respectively. Raw municipal survey archives and large intermediates are not stored in the game repository.

Rebuild the longitudinal paths from the small attributed tables in data. The optional first command re-extracts those tables from the complete surveys. The other steps require building footprints, the terrain mosaic, classified roadside and traffic records, and the original font referred to by the generators.

```sh
# Optional source re-extraction for comparison with tools/hk/data
"$PY" -B tools/hk/reduce_survey.py "$H" "$T" "$WORK/reduced"
"$PY" -B tools/hk/roads.py "$WORK/road"
"$PY" -B tools/hk/streets.py "$WORK/road" "$H" "$WORK/streets"
"$PY" -B tools/hk/furniture.py "$WORK/road" "$H" "$WORK"
"$PY" -B tools/hk/markings.py "$WORK/road" "$H" "$T" "$WORK"
```

Build the three regional groups following [Harbour](harbour/README.md), [Horizon](horizon/README.md) and [Twisk](twisk/README.md). Put their NPZ and tree outputs in WORK/harbour, WORK/horizon and WORK/twisk. Supply the matching generated trk16.csv or trk17.csv. Verify the assembled surfaces, then write indexed cells and instance lists.

```sh
"$PY" -B tools/hk/clearance.py "$WORK"
"$PY" -B tools/hk/cells.py "$WORK/streets" "$WORK/hk16" terrain structures street tunnel
"$PY" -B tools/hk/cells.py "$WORK/harbour" "$WORK/hk16" district landmarks
"$PY" -B tools/hk/cells.py "$WORK/horizon" "$WORK/hk16" skyline viaduct hills
"$PY" -B tools/hk/cells.py "$WORK/twisk" "$WORK/hk17" terrain landmarks district hills
"$PY" -B tools/hk/cells.py "$WORK/street17" "$WORK/hk17" street
cp "$WORK/harbour/trees.csv" "$WORK/hk16/"
cp "$WORK/twisk/trees.csv" "$WORK/twisk/understory.csv" "$WORK/hk17/"
"$GODOT" --headless --path . --script res://tools/hk/bake.gd -- trk16 "$WORK/hk16" terrain structures street tunnel district landmarks skyline viaduct hills woods markings
"$GODOT" --headless --path . --script res://tools/hk/bake.gd -- trk17 "$WORK/hk17" terrain landmarks district hills street woods understory markings
```

Generate the daylight masks and urban light field after all geometry is in place. Use the same external batch for the C++ module cache and the disposable Godot profile. Ghost identities are independent of the standard daily rotation.

```sh
export GUIA_LIGHT_DIR="$WORK/field" CLANG_MODULE_CACHE_PATH="$WORK/modules"
mkdir -p "$GUIA_LIGHT_DIR"
clang++ -std=c++17 -O3 -ffp-contract=off -Wall -Wextra -Wpedantic -Werror tools/guia/light_field.cpp -o "$GUIA_LIGHT_DIR/field"
python3 -B tools/guia/check_light.py "$GUIA_LIGHT_DIR/field"
"$GODOT" --headless --path . --script res://tools/guia/light_field.gd -- --harbour
(cd "$GUIA_LIGHT_DIR" && ./field)
"$GODOT" --headless --path . --script res://tools/guia/light_field.gd -- --harbour --pack
bash tools/sunlight/build.sh --hong-kong --write
for track in TRK-16 TRK-17; do
  for direction in fwd rev; do
    GHOST_TRACK=$track GHOST_DIR=$direction "$GODOT" --headless --audio-driver Dummy --fixed-fps 60 --path . --script res://tools/bake_ghosts.gd
  done
done
```
