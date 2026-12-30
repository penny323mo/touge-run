class_name CornerCoach
extends RefCounted
## Measure the curved part of each bend, excluding the straight before it. Distances
## increase in race order even on a reverse course or the second lap of a circuit.

var bends: Array[SectorPractice] = []
var samples: Dictionary = {}
var _next := 0
var _entry: Dictionary = {}
var _last_s := 0.0
var _first_recent := 0
const EXIT_WINDOW_M := 120.0


func _init(path: TrackPath, grid_s: float, finish_s: float) -> void:
	var i := path.index_at(grid_s)
	while i < path.count() - 1 and path.distance_at(i) < finish_s:
		var k := path.curvature[i]
		if is_zero_approx(k):
			i += 1
			continue
		var first := i
		while i < path.count() - 1 and path.curvature[i] * k > 0.0:
			i += 1
		if first == i or path.distance_at(first) < grid_s + 12.0 or path.distance_at(i) > finish_s:
			continue
		var bend := SectorPractice.new()
		bend.corner = bends.size() + 1
		bend.left = k > 0.0
		bend.start_s = path.distance_at(first)
		bend.finish_s = path.distance_at(i)
		bends.append(bend)
	reset(grid_s)


func reset(launch: float) -> void:
	_last_s = launch
	_next = 0
	samples = {}
	_entry = {}
	while _next < bends.size() and bends[_next].start_s < launch:
		_next += 1
	_first_recent = _next


func observe(s: float, time_ms: int, speed_kmh: float, contact := false) -> void:
	var previous := _last_s
	_last_s = s
	if absf(s - previous) > RaceDirector.MAX_STEP_M:
		_entry = {}
		while _next < bends.size() and bends[_next].finish_s <= s:
			_next += 1
		_first_recent = _next
		return
	if _next >= bends.size():
		return
	var bend := bends[_next]
	var speed := roundi(speed_kmh)
	if _entry.is_empty() and previous < bend.start_s and s >= bend.start_s:
		_entry = {"begin": time_ms, "entry": speed, "low": speed}
	if not _entry.is_empty():
		_entry.low = mini(int(_entry.low), speed)
		if contact:
			_entry.contact = true
	if s >= bend.finish_s:
		if not _entry.is_empty():
			_entry.exit = speed
			_entry.ms = maxi(1, time_ms - int(_entry.begin))
			samples[str(bend.corner)] = _entry
		_entry = {}
		_next += 1


## The pause shortcut is a snapshot. Never change existing map numbers,
## the finish coach's recommendations or the save key for a small bend.
## Only scan on pause, and only back to the end of the exit window.
func recent_bend(path: TrackPath, gates: PackedFloat32Array) -> SectorPractice:
	var latest := _next if not _entry.is_empty() else _next - 1
	for i in range(latest, _first_recent - 1, -1):
		var bend := bends[i]
		if _last_s > bend.finish_s + EXIT_WINDOW_M:
			break
		var recorded: Dictionary = samples.get(str(bend.corner), {})
		if _last_s < bend.start_s or (i != _next and recorded.is_empty()):
			continue
		var begin := path.index_at(bend.start_s)
		var end := path.index_at(bend.finish_s)
		if end - begin < 6:
			continue
		var radians := 0.0
		for k in range(begin, end):
			radians += absf(path.curvature[k]) * path.distance_at(1)
		if rad_to_deg(radians) < CornerFlow.MIN_ANGLE:
			continue
		var pick := SectorPractice.new()
		pick.corner = bend.corner
		pick.left = bend.left
		pick.start_s = bend.start_s
		pick.finish_s = bend.finish_s
		pick.sector = 1 + gates.bsearch(bend.start_s, false)
		pick.speeds = recorded.duplicate()
		pick.last_pass = not recorded.is_empty()
		return pick
	return null


## A measured loss beats a scrape, then favour the recommended sector.
## The best opportunity can be outside that sector. Use the actual gates.
func select_bend(sector: SectorPractice, previous: Dictionary, gates := PackedFloat32Array()) -> SectorPractice:
	var pick: SectorPractice
	var best_loss := 0
	var longest := 0
	var priority := -1
	for bend in bends:
		var key := str(bend.corner)
		if not samples.has(key):
			continue
		var dt := int(samples[key].ms)
		var old: Variant = previous.get(key)
		var prior := int(old.get("ms", 0)) if old is Dictionary else 0
		var loss := maxi(0, dt - prior) if prior > 0 else 0
		var in_sector := bend.start_s >= sector.start_s and bend.start_s < sector.finish_s
		var contact := bool(samples[key].get("contact", false))
		var weight := (2 if contact else 0) + (1 if in_sector else 0)
		var fallback := best_loss == 0 and (weight > priority or (weight == priority and dt > longest))
		if loss > best_loss or fallback:
			pick = bend
			pick.sector = sector.sector if gates.is_empty() else 1 + gates.bsearch(bend.start_s, false)
			pick.loss_ms = loss
			pick.contact = contact
			best_loss = loss
			longest = dt
			priority = weight
	return pick
