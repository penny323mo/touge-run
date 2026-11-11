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


static func all() -> Array:
	return [
		{"id": "TRK-01", "name": "MOUNTAIN PASS", "theme": "mountain", "segments": Trk01.SEGMENTS, "start_y": 120.0,
			"blurb": "Downhill touge. 3 hairpins."},
		{"id": "TRK-02", "name": "FOREST RUN", "theme": "forest", "segments": FOREST, "start_y": 60.0,
			"blurb": "Misty woodland. Flowing S-bends."},
		{"id": "TRK-03", "name": "SNOW RIDGE", "theme": "snow", "segments": SNOW, "start_y": 40.0,
			"blurb": "Low grip. Brake early."},
		{"id": "TRK-04", "name": "NIGHT CITY", "theme": "city", "segments": CITY, "start_y": 0.0,
			"blurb": "Flat streets. 90-degree corners."},
	]


static func get_def(id: String) -> Dictionary:
	for d: Dictionary in all():
		if d["id"] == id:
			return d
	return all()[0]


static func build_path(def: Dictionary) -> TrackPath:
	return TrackPath.from_segments(def["segments"], Vector3(0, float(def["start_y"]), 0), 0.0)


static func file_key(def: Dictionary) -> String:
	return String(def["id"]).to_lower().replace("-", "")   # "trk01"
