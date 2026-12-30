class_name SectorPractice
extends RefCounted
## Practice covers the timing gates of a sector or a single bend. Splits are cumulative race time.

var sector: int
var corner := 0
var left := false
var contact := false
var speeds: Dictionary = {}
var last_pass := false  ## Comparison source for a just-completed bend, independent of the full-lap ghost.
var start_s: float
var finish_s: float
var loss_ms: int = 0
var reference_start_ms: int = 0
var reference_ms: int = 0


func record_key(course_key: String) -> String:
	if corner > 0:
		return "%s-CORNER-%d" % [course_key, corner]
	return "%s-PRACTICE-%d" % [course_key, sector]


## Split timestamps always exclude reset penalties. Only compare complete runs
## with the same gates. Older save files may lack the unpenalised finish time.
static func durations(ends: Array) -> Array:
	var times := []
	var last := 0
	for stamp: Variant in ends:
		if typeof(stamp) not in [TYPE_INT, TYPE_FLOAT] or int(stamp) <= last:
			return []
		times.append(int(stamp) - last)
		last = int(stamp)
	return times


static func breakdown(director: RaceDirector, previous: Array) -> Dictionary:
	var ends := Array(director.splits_ms)
	ends.append(director.time_ms())
	var times := durations(ends)
	var best := durations(previous)
	var delta := []
	if best.size() == times.size():
		for i in times.size():
			delta.append(times[i] - best[i])
	return {"times": times, "delta": delta}


static func choose(director: RaceDirector, grid_s: float, previous: Array) -> SectorPractice:
	var report := breakdown(director, previous)
	var has_reference: bool = not report.delta.is_empty()
	var metrics: Array = report.delta if has_reference else report.times
	var gates := Array(director.checkpoints)
	gates.append(director.finish_s)
	var pick := SectorPractice.new()
	var largest := -INF
	for i in metrics.size():
		var metric := int(metrics[i])
		if metric > largest:
			largest = metric
			pick.sector = i + 1
			pick.start_s = grid_s if i == 0 else float(gates[i - 1])
			pick.finish_s = float(gates[i])
			pick.loss_ms = maxi(0, metric) if has_reference else 0
	return pick


func set_reference(splits: Array, elapsed_ms: int) -> void:
	# A legacy finish time on its own must never become a sector-one target.
	var times := durations(splits + [elapsed_ms])
	if times.size() != 3 or sector < 1 or sector > times.size():
		return
	reference_start_ms = 0 if sector == 1 else int(splits[sector - 2])
	reference_ms = int(times[sector - 1])


func approach_s(path: TrackPath, grid_s: float) -> float:
	if sector == 1 and corner == 0:
		return grid_s
	var fallback := maxf(grid_s, start_s - 80.0)
	for i in range(path.index_at(fallback), path.index_at(maxf(grid_s, start_s - 150.0)) - 1, -1):
		if is_zero_approx(path.curvature[i]):
			return path.distance_at(i)
	return fallback


func label() -> String:
	return Loc.t("LEFT T%d" if left else "RIGHT T%d") % corner
