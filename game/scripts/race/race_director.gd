class_name RaceDirector
extends RefCounted
## Time-attack race state (Master Plan §9). Pure logic: fed the car's distance along the track each
## frame. COUNTDOWN (input locked) -> RUNNING (timer, ordered checkpoints) -> FINISHED (result frozen).

enum Phase { COUNTDOWN, RUNNING, FINISHED }

const COUNTDOWN_S := 3.0
const RESET_PENALTY_MS := 2000        ## Master Plan §9.5 suggests 5 s; 2 s chosen to keep it forgiving (D-049)
const MAX_STEP_M := 60.0              ## progress jumps larger than this per update are ignored (teleport guard)

var phase: int = Phase.COUNTDOWN
var countdown_left: float = COUNTDOWN_S
var elapsed: float = 0.0              ## s of RUNNING time (pause-safe: only advances via update())
var penalty_ms: int = 0
var checkpoints: PackedFloat32Array = PackedFloat32Array()   ## distances (m), ascending
var splits_ms: PackedInt32Array = PackedInt32Array()         ## time at each passed checkpoint
var next_checkpoint: int = 0
var finish_s: float = 0.0
var valid: bool = true                ## false for dev starts (not from the start line): no record
var resets: int = 0
var _grid_s: float = 0.0
var _last_s: float = 0.0
var timing_gate: float = -1.0         ## sector practice run-up; clock starts as the car crosses this gate

signal checkpoint_passed(index: int, time_ms: int)
signal finished(final_ms: int)
signal countdown_tick(number: int)    ## 3, 2, 1, then 0 = GO


func start(track_length: float, start_s: float, with_countdown: bool = true, sectors: int = 3) -> void:
	finish_s = track_length - 40.0
	timing_gate = -1.0
	checkpoints.clear()
	for i in range(1, sectors):
		checkpoints.append(start_s + (finish_s - start_s) * float(i) / float(sectors))
	splits_ms.clear()
	next_checkpoint = 0
	elapsed = 0.0
	penalty_ms = 0
	resets = 0
	_grid_s = start_s
	_last_s = start_s
	valid = start_s < 60.0
	phase = Phase.COUNTDOWN if with_countdown else Phase.RUNNING
	countdown_left = COUNTDOWN_S if with_countdown else 0.0


## Counter for the clock panel. Keep the map and the public road coordinate
## in the full path's reference frame, including the run-off after the flag.
func timed_progress() -> float:
	if not is_finite(finish_s) or finish_s <= _grid_s:
		return 0.0
	return clampf(inverse_lerp(_grid_s, finish_s, _last_s), 0.0, 1.0)


func input_locked() -> bool:
	return phase != Phase.RUNNING


func update(dt: float, s: float) -> void:
	match phase:
		Phase.COUNTDOWN:
			var before := ceili(countdown_left)
			countdown_left -= dt
			var after := ceili(maxf(countdown_left, 0.0))
			if after != before:
				countdown_tick.emit(after)
			if countdown_left <= 0.0:
				phase = Phase.RUNNING
				_last_s = s
		Phase.RUNNING:
			if timing_gate >= 0.0:
				var step := s - _last_s
				var crossed := _last_s < timing_gate and s >= timing_gate and step <= MAX_STEP_M
				_last_s = s
				if not crossed:
					return
				elapsed = dt * (s - timing_gate) / step
				penalty_ms = 0
				timing_gate = -1.0
				return
			elapsed += dt
			if absf(s - _last_s) > MAX_STEP_M:
				_last_s = s           # teleport (recovery / dev): never counts as passing anything
				return
			while next_checkpoint < checkpoints.size() and _last_s < checkpoints[next_checkpoint] and s >= checkpoints[next_checkpoint]:
				splits_ms.append(time_ms())
				checkpoint_passed.emit(next_checkpoint, time_ms())
				next_checkpoint += 1
			# The finish only counts once every checkpoint has been taken, in order.
			if _last_s < finish_s and s >= finish_s and next_checkpoint >= checkpoints.size():
				phase = Phase.FINISHED
				finished.emit(final_ms())
			_last_s = s


## Ends the run early without a result that counts (chase battle: the rival got away).
func abort() -> void:
	if phase == Phase.RUNNING:
		valid = false
		phase = Phase.FINISHED
		finished.emit(final_ms())


func add_reset_penalty() -> void:
	if phase == Phase.RUNNING and timing_gate < 0.0:
		penalty_ms += RESET_PENALTY_MS
		resets += 1


func time_ms() -> int:
	return int(elapsed * 1000.0)


func final_ms() -> int:
	return time_ms() + penalty_ms


func countdown_number() -> int:
	return ceili(maxf(countdown_left, 0.0)) if phase == Phase.COUNTDOWN else 0
