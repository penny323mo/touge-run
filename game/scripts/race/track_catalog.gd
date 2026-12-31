class_name TrackCatalog
extends RefCounted
## All selectable tracks. Each entry is the single source of truth for its centreline (segments),
## theme (see TrackTheme) and menu text. Segment format: see TrackPath.

const ROAD_WIDTH := 7.0
const Melco := preload("res://game/scripts/core/melco_corner.gd")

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

## Closed circuits (one lap each; raced over "laps" laps). Original layouts built from the things
## that make real circuits work: a long pit straight into a heavy-braking first corner, a flowing
## middle sector of sweepers and esses, a hairpin as the overtaking place, a slow corner onto the
## straight. Lengths and the two closing straights were solved numerically so the lap joins up.
const CIRCUIT_RING: Array = [
	["S", 253.852000, 0.000000],
	["R", 52.1, 100.0, 0.000000],
	["S", 160.268000, 0.026000],
	["L", 84.7, 45.0, 0.000000],
	["R", 86.0, 85.0, -0.019276],
	["S", 270.642000, -0.019276],
	["R", 47.3, 110.0, -0.000000],
	["S", 224.372000, 0.026000],
	["L", 53.3, 50.0, 0.026000],
	["R", 58.7, 70.0, 0.000000],
	["S", 183.329363, -0.019276],
	["R", 70.2, 90.0, 0.000000],
	["S", 83.004132, 0.000000],
]

const CIRCUIT_STREET: Array = [
	["S", 301.685000, 0.000000],
	["R", 32.4, 170.0, 0.000000],
	["S", 160.118000, 0.000000],
	["L", 31.0, 160.0, 0.000000],
	["S", 116.897000, 0.000000],
	["R", 53.7, 50.0, 0.000000],
	["R", 47.4, 60.0, 0.000000],
	["S", 163.515000, 0.000000],
	["L", 41.8, 70.0, 0.000000],
	["R", 40.9, 90.0, 0.000000],
	["S", 208.517000, 0.000000],
	["R", 36.3, 120.0, 0.000000],
	["S", 108.240000, 0.000000],
	["L", 30.8, 45.0, 0.000000],
	["R", 40.0, 45.0, 0.000000],
	["S", 395.496183, 0.000000],
	["R", 55.1, 100.0, 0.000000],
	["S", 61.837557, 0.000000],
]

const CIRCUIT_HILL: Array = [
	["S", 330.556000, 0.000000],
	["R", 58.0, 90.0, 0.000000],
	["S", 161.695000, 0.055000],
	["L", 58.8, 40.0, 0.055000],
	["R", 51.7, 40.0, 0.055000],
	["S", 91.910000, 0.055000],
	["R", 40.8, 130.0, 0.055000],
	["S", 258.938000, -0.033866],
	["L", 76.7, 60.0, -0.033866],
	["R", 71.5, 60.0, -0.033866],
	["L", 43.3, 50.0, -0.033866],
	["R", 47.8, 50.0, -0.033866],
	["S", 193.852463, -0.033866],
	["R", 43.7, 140.0, 0.000000],
	["S", 191.721775, 0.000000],
]


## The coast climb builds to a tight uphill left, then opens out above the sea.
const TIDAL_ASCENT: Array = [
	["S", 180.0, 0.01],
	["R", 115.0, 65.0, 0.02],
	["S", 95.0, 0.03],
	["L", 65.0, 90.0, 0.035],
	["R", 85.0, 55.0, 0.04],
	["S", 145.0, 0.045],
	["L", 34.0, 150.0, 0.04],
	["S", 120.0, 0.035],
	["R", 74.0, 105.0, 0.025],
	["S", 90.0, 0.025],
	["L", 95.0, 55.0, 0.015],
	["R", 110.0, 50.0, 0.01],
	["S", 150.0, 0.005],
	["L", 145.0, 48.0, 0.0],
	["S", 185.0, 0.0],
]

## Paired woodland bends lead into a straight cut through the ridge and two offset switchbacks.
const CEDAR_RUN: Array = [
	["S", 150.0, 0.015],
	["L", 54.0, 82.0, 0.02],
	["R", 48.0, 98.0, 0.025],
	["S", 85.0, 0.03],
	["R", 46.0, 75.0, 0.03],
	["L", 58.0, 100.0, 0.02],
	["S", 260.0, 0.005],
	["R", 32.0, 150.0, -0.025],
	["S", 145.0, -0.035],
	["L", 40.0, 138.0, -0.03],
	["S", 95.0, -0.025],
	["R", 68.0, 75.0, -0.015],
	["L", 72.0, 58.0, -0.01],
	["S", 185.0, 0.0],
]

## A low-grip descent: a long opening sweeper, alternating esses, then a tightening right.
const GLACIER_DESCENT: Array = [
	["S", 165.0, -0.02],
	["L", 145.0, 85.0, -0.03],
	["S", 145.0, -0.04],
	["R", 88.0, 62.0, -0.045],
	["L", 72.0, 70.0, -0.04],
	["S", 95.0, -0.035],
	["R", 90.0, 90.0, -0.03],
	["S", 135.0, -0.035],
	["L", 58.0, 95.0, -0.04],
	["R", 82.0, 58.0, -0.035],
	["S", 135.0, -0.025],
	["L", 100.0, 55.0, -0.025],
	["S", 80.0, -0.02],
	["R", 82.0, 42.0, -0.02],
	["R", 44.0, 80.0, -0.015],
	["S", 185.0, -0.005],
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
		{"id": "TRK-09", "name": "GRAND RING", "theme": "mountain", "segments": CIRCUIT_RING, "start_y": 40.0, "circuit": true, "laps": 3,
			"blurb": "Circuit, 3 laps: fast sweepers"},
		{"id": "TRK-10", "name": "CITY CIRCUIT", "theme": "city", "segments": CIRCUIT_STREET, "start_y": 0.0, "circuit": true, "laps": 2,
			"blurb": "Circuit, 2 laps: hairpins and a chicane"},
		{"id": "TRK-11", "name": "HILL CIRCUIT", "theme": "sunset", "segments": CIRCUIT_HILL, "start_y": 40.0, "circuit": true, "laps": 2,
			"blurb": "Circuit, 2 laps: climb, crest, esses"},
		{"id": "TRK-12", "name": "TIDAL ASCENT", "theme": "coast", "segments": TIDAL_ASCENT, "start_y": 28.0,
			"blurb": "Uphill hairpin above the sea"},
		{"id": "TRK-13", "name": "CEDAR RUN", "theme": "forest", "segments": CEDAR_RUN, "start_y": 55.0,
			"tunnels": [[585.0, 725.0]], "blurb": "Tunnel straight into switchbacks"},
		{"id": "TRK-14", "name": "GLACIER DESCENT", "theme": "snow", "segments": GLACIER_DESCENT, "start_y": 105.0,
			"blurb": "Downhill esses, tightening right"},
	]


## Special courses have their own geodata bakes. Keep the standard rotation
## stable for daily challenges, the procedural course oven and existing saves.
const MACAU := {"id": "TRK-15", "name": "MACAU GUIA", "theme": "city", "segments": [],
	"start_y": 3.0, "circuit": true, "laps": 1, "guia": true, "blurb": "Special race · 1 lap", "width_label": "7 - 14 m"}
const HARBOUR := {"id": "TRK-16", "name": "TST HARBOUR", "theme": "city", "segments": [],
	"start_y": 3.58, "circuit": true, "laps": 1, "hong_kong": true, "tunnels": [[225.345, 353.765]],
	"blurb": "Hong Kong · 1 lap", "width_label": "6.4 - 14.6 m"}
const TWISK := {"id": "TRK-17", "name": "ROUTE TWISK", "theme": "mountain", "segments": [],
	"start_y": 30.87, "hong_kong": true, "blurb": "Hong Kong · 479 m summit", "width_label": "6.8 - 11.2 m"}
const SHUTO := {"id": "TRK-18", "name": "TOKYO C1", "theme": "city", "segments": [],
	"start_y": 12.95, "circuit": true, "laps": 1, "shuto": true,
	"tunnels": [[2289.098, 2651.114], [3753.161, 4535.194], [4845.208, 6011.258], [6485.278, 6643.285], [11301.484, 11401.488], [11969.513, 12255.525]],
	"blurb": "Tokyo · Inner Circular Route", "width_label": "7.5 - 12.4 m"}
const SPECIAL := [MACAU, HARBOUR, TWISK, SHUTO]


static func selectable() -> Array:
	return all() + SPECIAL


static var _surveys := {}
static var _crossings := {}


static func measured_course(course: Dictionary) -> bool:
	return course.get("guia", false) or course.get("hong_kong", false) or course.get("shuto", false)


## A second expressway or local street overhead intercepts rain but leaves
## the sides open. Do not give these sections a tunnel lighting environment.
static func below_bridge(course: Dictionary, metres: float) -> bool:
	if not course.get("shuto", false):
		return false
	var route := _survey(course)
	var s := route.length - metres if course.get("reverse_sun",false) else metres
	for span: Array in _crossings[file_key(course)]:
		if s < span[0]:
			return false
		if s <= span[1]:
			return true
	return false


static func _survey(def: Dictionary) -> TrackPath:
	var guia: bool = def.get("guia", false)
	var key := "guia" if guia else file_key(def)
	if not _surveys.has(key):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/resources/%s.json" % key))
		var p := TrackPath.new()
		p.length = data.length
		_crossings[key] = data.get("overhead", [])
		p.closed_survey = def.get("circuit", false)
		for lamp: Array in data.get("lamps", []):
			p.lamp_posts.append(Vector2(lamp[0],lamp[1]))
		var samples: Array = data.samples
		# Only Guia omits the repeated last sample in its source file.
		for i in samples.size() + int(guia):
			var pt: Array = samples[i % samples.size()]
			p.positions.append(Vector3(pt[0], pt[1], pt[2]))
			p.widths.append(Melco.half_width(i,pt[3]) if guia else pt[3])
			if guia:
				p.extra_side.append(Melco.inside(i) - LisboaRunoff.hotel_verge(i))
			p.headings.append(pt[4])
			p.curvature.append(pt[5])
			p.segment_index.append(0)
		_surveys[key] = p
	return _surveys[key]


## Standard courses: the listed ones plus the LONG version of each course that has one
## (id + "L": the same road carried on by TrackLong.EXT; own records, own baked scenery).
static var _every: Array = []

static func every() -> Array:
	if _every.is_empty():
		_every = all()
		for d: Dictionary in all():
			if TrackLong.EXT.has(d["id"]):
				var ext: Dictionary = TrackLong.EXT[d["id"]]
				var segs: Array = (d["segments"] as Array).duplicate()
				segs.append_array(ext["ext"])
				_every.append({"id": String(d["id"]) + "L", "name": d["name"], "theme": d["theme"], "segments": segs, "start_y": d["start_y"],
					"long": true, "base": d["id"], "tunnels": ext["tunnels"], "blurb": d["blurb"]})
	return _every


## The LONG (or, from a long one, the short) version of course `id`; `id` itself when there is none.
static func variant(id: String, long_course: bool) -> String:
	var base := String(get_def(id).get("base", id))
	return base + "L" if long_course and TrackLong.EXT.has(base) else base


static func get_def(id: String) -> Dictionary:
	for special: Dictionary in SPECIAL:
		if id == special.id:
			return special
	for d: Dictionary in every():
		if d["id"] == id:
			return d
	return all()[0]


## True when distance `s` along the course is inside one of its tunnels (with `margin` m either side).
static func in_tunnel(def: Dictionary, s: float, margin: float = 0.0) -> bool:
	for t: Array in def.get("tunnels", []):
		if s >= float(t[0]) - margin and s <= float(t[1]) + margin:
			return true
	return false


## The road as it is raced: a circuit's lap repeated "laps" times (the scenery is built from one lap).
static func build_race_path(def: Dictionary, reverse: bool = false) -> TrackPath:
	return build_path(def, reverse).for_race(int(def.get("laps", 1)))


## The course driven finish -> start: tunnel spans re-measured from the other end (they were left in
## forward distances, so in reverse the tunnel was built away from its hill until 2026-11-17).
static func reversed_def(def: Dictionary, length: float) -> Dictionary:
	var d := def.duplicate()
	d["reverse_sun"] = not def.get("reverse_sun", false)
	var t: Array = []
	for span: Array in def.get("tunnels", []):
		t.append([length - float(span[1]), length - float(span[0])])
	d["tunnels"] = t
	return d


static func build_path(def: Dictionary, reverse: bool = false) -> TrackPath:
	var p := _survey(def) if measured_course(def) else TrackPath.from_segments(def["segments"], Vector3(0, float(def["start_y"]), 0), 0.0)
	return p.reversed() if reverse else p


## Key for best times: direction is a separate leaderboard.
static func run_key(def: Dictionary, reverse: bool) -> String:
	return String(def["id"]) + ("-REV" if reverse else "")


static func file_key(def: Dictionary) -> String:
	return String(def["id"]).to_lower().replace("-", "")   # "trk01"
