class_name RallyRules
extends RefCounted
## Endless rally scoring: a clock that runs down, topped up at every checkpoint; the run ends when
## it reaches zero and the score is the distance covered. Pure (unit tested).

const START_S := 45.0
const MAX_S := 75.0                ## the clock never holds more than this
const REF_SPEED_START := 17.0      ## m/s a checkpoint's bonus assumes at the start (generous)...
const REF_SPEED_END := 27.0        ## ...and from gate RAMP_GATES on (a clean, quick drive just keeps up)
const RAMP_GATES := 30
const LOW_S := 10.0                ## HUD warning below this

const MAX_SHARED_GATES := 100
var checkpoint_ms := PackedInt32Array()
var time_left: float = START_S
var gates: int = 0
var distance_m: float = 0.0
var over: bool = false
var pace: float = 1.0              ## < 1 on slippery stages: checkpoints assume a slower car and pay more


func reset() -> void:
	time_left = START_S
	gates = 0
	checkpoint_ms.clear()
	distance_m = 0.0
	over = false


## Call while the race is running. `travelled_m` = distance from the start line.
func step(dt: float, travelled_m: float) -> void:
	if over:
		return
	distance_m = maxf(distance_m, travelled_m)
	time_left = maxf(time_left - dt, 0.0)
	over = time_left <= 0.0


static func bonus_for(section_m: float, gate_index: int, pace_k: float = 1.0) -> float:
	return section_m / pace_k / lerpf(REF_SPEED_START, REF_SPEED_END, clampf(float(gate_index) / float(RAMP_GATES), 0.0, 1.0))


## A checkpoint at the end of a `section_m` long section. Returns the seconds added.
func pass_gate(section_m: float, elapsed_ms: int = 0) -> float:
	if over:
		return 0.0
	var before := time_left
	time_left = minf(time_left + bonus_for(section_m, gates, pace), MAX_S)
	if gates < MAX_SHARED_GATES and elapsed_ms > 0:
		checkpoint_ms.append(elapsed_ms)
	gates += 1
	return time_left - before


static func is_new_best(distance: float, best: float) -> bool:
	return distance > best + 0.5


func share_splits() -> String:
	var parts := PackedStringArray()
	for ms in checkpoint_ms:
		parts.append(str(ms))
	return ".".join(parts)


## One cumulative millisecond timestamp per gate. Reject the entire series on a
## bad field so that a missing time can never shift later gate comparisons.
static func parse_splits(value: String, target_m: int) -> PackedInt32Array:
	var times := PackedInt32Array()
	if target_m <= 0 or value.length() > 8 * MAX_SHARED_GATES:
		return times
	var previous := 0
	for part in value.split("."):
		if times.size() >= MAX_SHARED_GATES or part.length() > 7 or not part.is_valid_int():
			return PackedInt32Array()
		var ms := int(part)
		var limit := START_S if times.is_empty() else MAX_S
		if str(ms) != part or ms <= previous or ms - previous > limit * 1000:
			return PackedInt32Array()
		times.append(ms)
		previous = ms
	return times
