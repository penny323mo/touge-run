class_name CornerCoach
extends RefCounted
## Measure the curved part of each bend, excluding the straight before it. Distances
## increase in race order even on a reverse course or the second lap of a circuit.

var bends: Array[SectorPractice] = []
var samples: Dictionary = {}
var _next := 0
var _entry: Dictionary = {}
var _last_s := 0.0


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


func observe(s: float, time_ms: int, speed_kmh: float) -> void:
	var previous := _last_s
	_last_s = s
	if _next >= bends.size():
		return
	if absf(s - previous) > RaceDirector.MAX_STEP_M:
		_entry = {}
		while _next < bends.size() and bends[_next].finish_s <= s:
			_next += 1
		return
	var bend := bends[_next]
	var speed := roundi(speed_kmh)
	if _entry.is_empty() and previous < bend.start_s and s >= bend.start_s:
		_entry = {"begin": time_ms, "entry": speed, "low": speed}
	if not _entry.is_empty():
		_entry.low = mini(int(_entry.low), speed)
	if s >= bend.finish_s:
		if not _entry.is_empty():
			_entry.exit = speed
			_entry.ms = maxi(1, time_ms - int(_entry.begin))
			samples[str(bend.corner)] = _entry
		_entry = {}
		_next += 1


## If there is no positive loss against a prior best, offer the longest timed
## bend in the recommended sector without labelling it as lost time.
func select_bend(sector: SectorPractice, previous: Dictionary) -> SectorPractice:
	var pick: SectorPractice
	var best_loss := 0
	var longest := 0
	var preferred := false
	for bend in bends:
		var key := str(bend.corner)
		if not samples.has(key):
			continue
		var dt := int(samples[key].ms)
		var loss := maxi(0, dt - int(previous.get(key, {}).get("ms", dt)))
		var in_sector := bend.start_s >= sector.start_s and bend.start_s < sector.finish_s
		var fallback := best_loss == 0 and ((in_sector and not preferred) or (in_sector == preferred and dt > longest))
		if loss > best_loss or fallback:
			pick = bend
			pick.sector = sector.sector
			pick.loss_ms = loss
			best_loss = loss
			longest = dt
			preferred = in_sector
	return pick
