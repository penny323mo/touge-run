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

var time_left: float = START_S
var gates: int = 0
var distance_m: float = 0.0
var over: bool = false
var pace: float = 1.0              ## < 1 on slippery stages: checkpoints assume a slower car and pay more


func reset() -> void:
	time_left = START_S
	gates = 0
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
func pass_gate(section_m: float) -> float:
	if over:
		return 0.0
	var before := time_left
	time_left = minf(time_left + bonus_for(section_m, gates, pace), MAX_S)
	gates += 1
	return time_left - before


static func is_new_best(distance: float, best: float) -> bool:
	return distance > best + 0.5
