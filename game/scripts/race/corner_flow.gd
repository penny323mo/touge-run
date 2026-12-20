class_name CornerFlow
extends RefCounted
## Driving feedback only. Read a complete stretch of curved road, including the
## first few metres of its exit. Fast entries alone never earn an award.
const SETTLE_M := 6.0
const MIN_ANGLE := 28.0
const SHOW_S := 1.55
const MIN_SLIDE_S := 0.22
const MIN_CLEAR_S := 0.9

class Turn:
	var start: int
	var end: int
	var clear: int
	var left: bool
	var linked: bool
	var reference: float

var turns: Array[Turn] = []
var chain := 0
var best := 0
var clean := 0
var slides := 0
var age := 99.0
var kmh := 0
var drift := false
var left := false
var linked := false
var _next := 0
var _last := -1
var _armed := false
var _eligible := false
var _slide_s := 0.0
var _moving_s := 0.0
var _travel := 0.0
var _peak_slip := 0.0
var _low := 0.0
var _lateral_limit := 0.0
var _half_length := 0.0
var _clear_s := 99.0


func _init(path: TrackPath, spec: CarSpec) -> void:
	# A compound bend or a pair of adjoining esses gets one award on exit.
	var n := path.count() - 1
	if n < 2 or path.length <= 0.0:
		return
	var step := path.length / n
	var i := 0
	_half_length = spec.length * 0.5
	_lateral_limit = TrackBuilder.RAIL_OFFSET - spec.width * 0.5
	while i < n:
		if is_zero_approx(path.curvature[i]):
			i += 1
			continue
		var turn := Turn.new()
		turn.start = i
		turn.left = path.curvature[i] > 0.0
		var angle := 0.0
		var peak := 0.0
		while i < n and not is_zero_approx(path.curvature[i]):
			var k := path.curvature[i]
			turn.linked = turn.linked or (k > 0.0) != turn.left
			peak = maxf(peak, absf(k))
			angle += absf(k) * step
			i += 1
		turn.end = i
		turn.clear = i + ceili(SETTLE_M / step)
		if rad_to_deg(angle) < MIN_ANGLE or turn.clear > n or i - turn.start < 6:
			continue
		turn.reference = minf(spec.max_speed * 3.6, sqrt(spec.max_lateral_accel / peak) * 3.6)
		turns.append(turn)


## Only promise groups that can actually be entered and cleared between the timing gates.
func available(launch_index: int, finish_index: int) -> int:
	var count := 0
	for turn in turns:
		if turn.start > launch_index and turn.clear < finish_index:
			count += 1
	return count


static func next_link(record: int, count: int) -> int:
	if record >= count:
		return 0
	return mini(count, 3 if record < 3 else record + 1)


func reset(index: int) -> void:
	chain = 0
	best = 0
	clean = 0
	slides = 0
	age = 99.0
	kmh = 0
	_next = 0
	_last = index
	_armed = false
	_eligible = false
	left = false
	drift = false
	linked = false
	_clear_s = 99.0
	while _next < turns.size() and index >= turns[_next].start:
		_next += 1


func break_chain() -> void:
	_eligible = false
	chain = 0
	_clear_s = 0.0
	age = 99.0


## Sample once per simulation tick. idx is the actual nearest road sample,
## alignment the dot product of the car's nose and the road tangent at idx.
func observe(dt: float, idx: int, t: CarTelemetry, alignment: float, contact: bool, lateral := 0.0, side_speed := 0.0) -> bool:
	age += dt
	_clear_s += dt
	var previous := _last
	_last = idx
	var skip := idx < previous or idx - previous > 3
	if contact or skip or t.forward_speed_mps < -0.5:
		break_chain()
	if _next >= turns.size():
		return false
	var turn := turns[_next]
	if previous < turn.start and idx >= turn.start:
		_armed = true
		_eligible = _clear_s >= MIN_CLEAR_S and not skip
		_slide_s = 0.0
		_travel = 0.0
		_moving_s = 0.0
		_peak_slip = 0.0
		_low = t.speed_kmh
	if _armed:
		var slip := absf(t.slip_angle_deg)
		_eligible = _eligible and t.on_ground and t.forward_speed_mps > 0.0 and alignment > 0.45
		_low = minf(_low, t.speed_kmh)
		_peak_slip = maxf(_peak_slip, slip)
		_moving_s += dt
		_travel += dt * t.speed_kmh
		if idx < turn.end and t.drift_state == "DRIFTING" and slip >= DriftScore.MIN_SLIP_DEG and t.speed_kmh >= DriftScore.MIN_SPEED_KMH:
			_slide_s += dt
	if idx < turn.clear:
		return false
	_next += 1
	var complete := _armed and _eligible and _moving_s >= 0.35
	_armed = false
	var held := _slide_s >= MIN_SLIDE_S
	# Even with the nose straight, lateral momentum can be carrying the car
	# into the barrier. Parallel running right at the edge is still allowed.
	var nose := _half_length * sqrt(maxf(0.0, 1.0 - alignment * alignment))
	var clear_line := absf(lateral + 0.60 * side_speed) + nose <= _lateral_limit
	var steady := clear_line and alignment >= 0.96 and absf(t.slip_angle_deg) <= 9.0 and absf(t.yaw_rate) <= 0.7
	var quick := _low >= maxf(24.0, 0.55 * turn.reference) and _travel >= _moving_s * turn.reference * 0.70 and t.speed_kmh >= turn.reference * 0.70
	if not complete or not steady or not quick or _peak_slip > 43.0 or (not held and _peak_slip > 12.0):
		chain = 0
		return false
	drift = held
	left = turn.left
	linked = turn.linked
	kmh = roundi(t.speed_kmh)
	age = 0.0
	chain += 1
	best = maxi(best, chain)
	if drift:
		slides += 1
	else:
		clean += 1
	return true


func snapshot() -> Dictionary:
	return {"clean": clean, "slides": slides, "streak": chain, "best": best, "kmh": kmh,
		"left": left, "linked": linked, "slide": drift, "active": age < SHOW_S, "group": _next}
