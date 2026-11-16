class_name TrackCatalog
extends RefCounted
## All selectable tracks. Each entry is the single source of truth for its centreline (segments),
## theme (see TrackTheme) and menu text. Segment format: see TrackPath.

const ROAD_WIDTH := 7.0

const FOREST: Array = [
	["S", 160.0, -0.01],
	["L", 80.0, 45.0, -0.02],
	["S", 80.0, -0.03],
	["R", 55.0, 70.0, -0.03],
	["S", 60.0, -0.02],
	["L", 45.0, 60.0, -0.02],     # S-bend
	["R", 45.0, 75.0, -0.02],
	["S", 120.0, -0.02],
	["L", 22.0, 170.0, -0.03],    # hairpin
	["S", 100.0, 0.02],
	["R", 60.0, 55.0, 0.03],
	["S", 90.0, 0.03],
	["L", 70.0, 80.0, 0.02],
	["S", 70.0, 0.0],
	["R", 35.0, 100.0, 0.0],
	["S", 140.0, -0.02],
	["L", 50.0, 60.0, -0.02],
	["R", 28.0, 150.0, -0.03],
	["S", 180.0, -0.01],
]

const SNOW: Array = [
	["S", 180.0, 0.01],
	["R", 110.0, 50.0, 0.02],
	["S", 100.0, 0.02],
	["L", 85.0, 70.0, 0.03],
	["S", 120.0, 0.03],
	["R", 60.0, 90.0, 0.02],
	["S", 90.0, 0.0],
	["L", 40.0, 120.0, 0.0],
	["S", 150.0, -0.02],
	["R", 30.0, 165.0, -0.03],    # hairpin
	["S", 130.0, -0.03],
	["L", 70.0, 60.0, -0.02],     # S-bend
	["R", 70.0, 60.0, -0.02],
	["S", 200.0, -0.01],
	["L", 45.0, 100.0, 0.0],
	["S", 160.0, 0.0],
]

## Stacked switchbacks down a ridge at sunset: five hairpins, two fast sweepers, an S-bend to the line.
const SUNSET: Array = [
	["S", 150.0, -0.03],
	["R", 24.0, 180.0, -0.04],
	["S", 115.0, -0.05],
	["L", 24.0, 180.0, -0.04],
	["S", 115.0, -0.05],
	["R", 26.0, 180.0, -0.04],
	["S", 115.0, -0.05],
	["L", 24.0, 180.0, -0.04],
	["S", 115.0, -0.05],
	["R", 28.0, 180.0, -0.04],
	["S", 140.0, -0.04],
	["L", 70.0, 80.0, -0.03],
	["S", 110.0, -0.02],
	["R", 90.0, 60.0, -0.02],
	["S", 90.0, -0.01],
	["L", 55.0, 50.0, -0.01],     # S-bend before the line
	["R", 55.0, 50.0, -0.01],
	["S", 170.0, -0.01],
]

## Fast cliff road above the sea: long sweepers, one tighter right, two S-bends. No switchbacks.
const COAST: Array = [
	["S", 200.0, 0.0],
	["R", 140.0, 40.0, -0.01],
	["S", 120.0, -0.02],
	["L", 100.0, 55.0, -0.01],
	["S", 90.0, 0.0],
	["R", 80.0, 50.0, 0.01],      # S-bend
	["L", 80.0, 50.0, 0.02],
	["S", 180.0, 0.02],
	["L", 160.0, 35.0, 0.01],
	["S", 100.0, 0.0],
	["R", 60.0, 80.0, -0.01],
	["S", 120.0, -0.02],
	["L", 70.0, 70.0, -0.02],
	["S", 220.0, -0.01],
	["R", 110.0, 45.0, 0.0],      # S-bend
	["L", 110.0, 45.0, 0.0],
	["S", 200.0, 0.0],
]

## Night run over a pass: climbs through linked bends to a summit hairpin, then drops down the far side.
const NIGHT: Array = [
	["S", 180.0, 0.02],
	["L", 60.0, 60.0, 0.04],
	["S", 80.0, 0.05],
	["R", 45.0, 90.0, 0.05],
	["S", 70.0, 0.04],
	["L", 38.0, 110.0, 0.04],
	["S", 150.0, 0.03],
	["R", 24.0, 175.0, 0.01],     # summit hairpin
	["S", 120.0, -0.04],
	["L", 50.0, 70.0, -0.05],
	["R", 50.0, 70.0, -0.05],     # S-bend on the descent
	["S", 170.0, -0.04],
	["L", 30.0, 140.0, -0.04],
	["S", 90.0, -0.03],
	["R", 70.0, 60.0, -0.02],
	["S", 180.0, -0.01],
]

const CITY: Array = [
	["S", 220.0, 0.0],
	["R", 20.0, 90.0, 0.0],
	["S", 140.0, 0.0],
	["L", 20.0, 90.0, 0.0],
	["S", 180.0, 0.0],
	["L", 22.0, 90.0, 0.0],
	["S", 100.0, 0.0],
	["R", 18.0, 90.0, 0.0],
	["S", 120.0, 0.0],
	["R", 18.0, 90.0, 0.0],
	["S", 260.0, 0.0],
	["R", 120.0, 90.0, 0.0],      # expressway sweep
	["S", 200.0, 0.0],
	["L", 35.0, 35.0, 0.0],       # chicane
	["R", 35.0, 35.0, 0.0],
	["S", 150.0, 0.0],
	["R", 25.0, 90.0, 0.0],
	["S", 180.0, 0.0],
]

## Long stage (about two and a half minutes): climbs to a pass through two hairpins, a tunnel under
## the crest, a fast descent with an S-bend and a third hairpin, a second tunnel, then rolling hills
## to the line. Lined with cherry trees in bloom the whole way.
const SAKURA: Array = [
	["S", 200.0, 0.0],
	["R", 90.0, 40.0, 0.02],
	["S", 140.0, 0.04],
	["L", 60.0, 70.0, 0.04],
	["S", 100.0, 0.03],
	["R", 45.0, 80.0, 0.02],
	["S", 90.0, 0.03],
	["L", 30.0, 150.0, 0.03],     # hairpin
	["S", 160.0, 0.05],
	["R", 28.0, 160.0, 0.04],     # hairpin
	["S", 240.0, 0.0],            # crest: tunnel
	["L", 120.0, 50.0, -0.02],
	["S", 180.0, -0.05],
	["R", 70.0, 60.0, -0.05],     # S-bend
	["L", 70.0, 60.0, -0.04],
	["S", 120.0, -0.03],
	["L", 40.0, 110.0, -0.04],
	["S", 150.0, -0.05],
	["R", 26.0, 170.0, -0.05],    # hairpin
	["S", 200.0, -0.03],
	["L", 80.0, 70.0, -0.02],
	["S", 260.0, 0.0],            # tunnel
	["R", 100.0, 45.0, 0.02],
	["S", 150.0, 0.04],
	["L", 50.0, 90.0, 0.03],
	["R", 50.0, 90.0, 0.02],
	["S", 180.0, 0.0],
	["L", 35.0, 120.0, -0.03],
	["S", 140.0, -0.04],
	["R", 60.0, 75.0, -0.03],
	["S", 300.0, -0.01],
]


static func all() -> Array:
	return [
		{"id": "TRK-01", "name": "MOUNTAIN PASS", "theme": "mountain", "segments": Trk01.SEGMENTS, "start_y": 120.0,
			"blurb": "Downhill, 3 hairpins"},
		{"id": "TRK-02", "name": "FOREST RUN", "theme": "forest", "segments": FOREST, "start_y": 60.0,
			"blurb": "Misty, flowing bends"},
		{"id": "TRK-03", "name": "SNOW RIDGE", "theme": "snow", "segments": SNOW, "start_y": 40.0,
			"blurb": "Low grip, brake early"},
		{"id": "TRK-04", "name": "DOWNTOWN DUSK", "theme": "city", "segments": CITY, "start_y": 0.0,
			"blurb": "Street circuit, 90-degree turns"},
		{"id": "TRK-05", "name": "SUNSET HAIRPINS", "theme": "sunset", "segments": SUNSET, "start_y": 90.0,
			"blurb": "Five stacked hairpins"},
		{"id": "TRK-06", "name": "COAST HIGHWAY", "theme": "coast", "segments": COAST, "start_y": 40.0,
			"blurb": "Fast sweepers above the sea"},
		{"id": "TRK-07", "name": "MIDNIGHT PASS", "theme": "night", "segments": NIGHT, "start_y": 30.0,
			"blurb": "Dark climb, headlights only"},
		{"id": "TRK-08", "name": "SAKURA PASS", "theme": "sakura", "segments": SAKURA, "start_y": 60.0, "long": true,
			"tunnels": [[1075.0, 1255.0], [2470.0, 2670.0]], "blurb": "Long stage: climbs, tunnels, blossom"},
	]


static func get_def(id: String) -> Dictionary:
	for d: Dictionary in all():
		if d["id"] == id:
			return d
	return all()[0]


## True when distance `s` along the course is inside one of its tunnels (with `margin` m either side).
static func in_tunnel(def: Dictionary, s: float, margin: float = 0.0) -> bool:
	for t: Array in def.get("tunnels", []):
		if s >= float(t[0]) - margin and s <= float(t[1]) + margin:
			return true
	return false


static func build_path(def: Dictionary, reverse: bool = false) -> TrackPath:
	var p := TrackPath.from_segments(def["segments"], Vector3(0, float(def["start_y"]), 0), 0.0)
	return p.reversed() if reverse else p


## Key for best times: direction is a separate leaderboard.
static func run_key(def: Dictionary, reverse: bool) -> String:
	return String(def["id"]) + ("-REV" if reverse else "")


static func file_key(def: Dictionary) -> String:
	return String(def["id"]).to_lower().replace("-", "")   # "trk01"
