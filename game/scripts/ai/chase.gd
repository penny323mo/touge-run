class_name Chase
extends RefCounted
## Chase battle ("cat and mouse"): the rival starts down the road and the player has to reel it in
## and be in front at the flag. Let it get too far away and the battle is lost on the spot.
## Pure rules, fed the gap along the road each physics frame (unit tested); main.gd owns the cars.

const HEAD_M := 50.0            ## the rival's head start on the grid
const LEAD_HEAD_M := 18.0       ## lead battle: the player's head start (the rival sits right behind)
const WARN_M := 110.0           ## HUD warning from this gap
const ESCAPE_M := 170.0         ## beyond this gap...
const ESCAPE_HOLD_S := 3.0      ## ...for this long, the rival has got away
const PASS_CLEAR_M := 2.0        ## a pass counts once the passing car is this far clear
const TAIL_M := 15.0            ## within this distance behind counts as "on its tail"

var tail_s: float = 0.0         ## time spent right behind the rival
var closest_m: float = HEAD_M   ## smallest gap seen while behind
var passes: int = 0             ## times the player went from behind to in front
var escaped: bool = false
var lead: bool = false          ## lead battle: the PLAYER is the car in front, the rival does the chasing
var _away_s: float = 0.0
var _was_behind: bool = true


func reset() -> void:
	tail_s = 0.0
	closest_m = LEAD_HEAD_M if lead else HEAD_M
	passes = 0
	escaped = false
	_away_s = 0.0
	_was_behind = true


## In a lead battle the same rules are read from the rival's seat: tail_s = time it sat on the
## player's bumper, passes = times it got by, escaped = the player pulled clean away.
## gap_m = rival distance - player distance along the road (+ = rival in front).
func step(dt: float, gap_m: float) -> void:
	if escaped:
		return
	if lead:
		gap_m = -gap_m
	# 2 m of hysteresis: two cars door to door through a bend must not count as pass after pass.
	var behind := gap_m > (-PASS_CLEAR_M if _was_behind else PASS_CLEAR_M)
	if behind:
		closest_m = minf(closest_m, gap_m)
		if gap_m <= TAIL_M:
			tail_s += dt
	elif _was_behind:
		passes += 1
	_was_behind = behind
	_away_s = _away_s + dt if gap_m > ESCAPE_M else 0.0
	escaped = _away_s >= ESCAPE_HOLD_S


## 0 (fine) .. 1 (about to lose it): drives the HUD warning.
static func danger(gap_m: float) -> float:
	return clampf((gap_m - WARN_M) / (ESCAPE_M - WARN_M), 0.0, 1.0)
