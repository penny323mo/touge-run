class_name LapChallenge
extends RefCounted
## Local comparison with a friend's time. Nothing from a link is a saved
## record or verified race result. Empty gates opt out of sector comparison.

const MAX_MS := 86400000
var target: int
var gates: Array = []
var sectors: Array = []


static func _clock(value: String) -> int:
	if value.length() > 8 or not value.is_valid_int():
		return 0
	var n := value.to_int()
	return n if n > 0 and n <= MAX_MS and str(n) == value else 0


static func parse(track: String, car: String, mark: String, splits: String) -> LapChallenge:
	var clock := _clock(mark)
	if clock == 0 or splits.length() > 26:
		return null
	if TrackCatalog.get_def(track).id != track or CarCatalog.get_def(car).id != car:
		return null
	var run := LapChallenge.new()
	run.target = clock
	if not splits.is_empty():
		var parts := splits.split(".")
		if parts.size() != 3:
			return null
		for part: String in parts:
			run.gates.append(_clock(part))
		run.sectors = SectorPractice.durations(run.gates)
		var penalty := clock - int(run.gates[-1])
		if run.sectors.size() != 3 or penalty < 0 or penalty % RaceDirector.RESET_PENALTY_MS != 0:
			return null
	return run


static func encode_gates(splits: Array, elapsed: int) -> String:
	if splits.size() != 2 or elapsed > MAX_MS or SectorPractice.durations(splits + [elapsed]).size() != 3:
		return ""
	return "%d.%d.%d" % [splits[0], splits[1], elapsed]


func compare(final_ms: int) -> int:
	return final_ms - target
