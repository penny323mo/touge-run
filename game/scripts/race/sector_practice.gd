class_name SectorPractice
extends RefCounted
## Practice covers the exact gates of a completed time attack. Splits are cumulative race time.

var sector: int
var corner := 0
var left := false
var speeds: Dictionary = {}
var start_s: float
var finish_s: float
var loss_ms: int = 0
var reference_start_ms: int = 0
var reference_ms: int = 0


func record_key(course_key: String) -> String:
	if corner > 0:
		return "%s-CORNER-%d" % [course_key, corner]
	return "%s-PRACTICE-%d" % [course_key, sector]


static func choose(director: RaceDirector, grid_s: float, previous: Array) -> SectorPractice:
	var ends := Array(director.splits_ms)
	ends.append(director.time_ms())
	var gates := Array(director.checkpoints)
	gates.append(director.finish_s)
	var pick := SectorPractice.new()
	var largest := -INF
	var has_reference := previous.size() == ends.size() and int(previous[-1]) > 0
	for i in ends.size():
		var duration := int(ends[i]) - (0 if i == 0 else int(ends[i - 1]))
		var metric := duration
		if has_reference:
			metric -= int(previous[i]) - (0 if i == 0 else int(previous[i - 1]))
		if metric > largest:
			largest = metric
			pick.sector = i + 1
			pick.start_s = grid_s if i == 0 else float(gates[i - 1])
			pick.finish_s = float(gates[i])
			pick.loss_ms = maxi(0, metric) if has_reference else 0
	return pick


func set_reference(splits: Array, elapsed_ms: int) -> void:
	if sector > splits.size() + 1 or elapsed_ms <= 0:
		return
	reference_start_ms = 0 if sector == 1 else int(splits[sector - 2])
	reference_ms = (elapsed_ms if sector == splits.size() + 1 else int(splits[sector - 1])) - reference_start_ms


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
