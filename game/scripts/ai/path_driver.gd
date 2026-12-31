class_name PathDriver
extends RefCounted
## Minimal pure-pursuit driver producing VehicleInputFrame from a TrackPath.
## Used by the end-to-end track test now; seed of the P1 AI opponent later.

const AERO_END := CarSpec.AERO_CAP / CarSpec.AERO_RATIO
const AERO_END_SQ := AERO_END * AERO_END

# Only configure_assist opts in. A rival's authored pace stays independent.
var _grip_per_v2 := 0.0
var _brake_per_v2 := 0.0
var _service := PackedFloat32Array()
var _hairpins_only := false
var path: TrackPath
var lat_accel_budget: float = 7.5   ## m/s² used to choose corner speed
var tight_bend_extra_grip: float = 0.0   ## extra lateral acceleration available when sliding in tight bends
var brake_decel: float = 6.5        ## m/s² assumed when planning braking
var max_speed: float = 43.0
var index: int = 0
var lane: float = 0.0               ## m right of the centreline the driver aims at (versus mode: passing room)


func _init(p: TrackPath) -> void:
	path = p


## "Beginner" input: throttle pinned, never brakes, steers hard at the road ahead (full stick in
## corners). Used to prove the handling is forgiving: this must get round every track.
func drive_flat_out(car: ArcadeCar) -> VehicleInputFrame:
	index = path.nearest_index(car.global_position, index)
	var look := index + int((8.0 + car.state.speed() * 0.5) / TrackPath.DS)
	var to := path.positions[mini(look, path.count() - 1)] - car.global_position
	var ang := atan2(to.dot(car.global_transform.basis.x), to.dot(-car.global_transform.basis.z))
	var f := VehicleInputFrame.new()
	f.steer = clampf(ang * 3.5, -1.0, 1.0)
	f.throttle = 1.0
	return f


func drive(car: ArcadeCar) -> VehicleInputFrame:
	index = path.nearest_index(car.global_position, index)
	var v := car.state.speed()
	var look := index + int((6.0 + v * 0.45) / TrackPath.DS)
	look = mini(look, path.count() - 1)
	var target := path.positions[look] + path.right(look) * lane
	var to := target - car.global_position
	var fwd := -car.global_transform.basis.z
	var right := car.global_transform.basis.x
	var ang := atan2(to.dot(right), to.dot(fwd))  # + = target to the right
	var f := VehicleInputFrame.new()
	f.steer = clampf(ang * 2.2, -0.55, 0.55)   # stays below the auto-drift threshold: this driver corners on grip
	var allowed := allowed_speed(index, v)
	if v < allowed - 1.0:
		f.throttle = 1.0
	elif v > allowed + 1.0:
		f.brake = clampf((v - allowed) / 4.0, 0.2, 1.0)
	else:
		f.throttle = 0.35
	return f


func progress() -> float:
	return path.distance_at(index)


func configure_assist(spec: CarSpec, brake_level: int = 0) -> void:
	# A fast sweeper stays on tyre grip. Only tight turns get an allowance for a slide.
	# Both cornering limits and brake force already include surface grip.
	lat_accel_budget = spec.max_lateral_accel * 0.95
	tight_bend_extra_grip = (spec.drift_max_lateral_accel - spec.max_lateral_accel) * 0.4 if spec.auto_drift else 0.0
	brake_decel = spec.brake_force * 0.85
	_grip_per_v2 = spec.aero_grip * 0.95 * CarSpec.AERO_RATIO * CarSpec.AERO_RATIO
	_brake_per_v2 = spec.aero_brake * 0.85 * CarSpec.AERO_RATIO * CarSpec.AERO_RATIO
	max_speed = spec.max_speed
	_service.clear()
	_hairpins_only = false
	# At maximum braking keep grip in reserve. An explicit handbrake
	# request still bypasses assistance in ControlPrefs.
	var powered := not spec.transmission.is_empty()
	if brake_level == ControlPrefs.MAX_LEVEL:
		if powered:
			tight_bend_extra_grip = 0.0
		_hairpins_only = not powered and spec.auto_drift
		_plan_service(spec)
	elif powered:
		_plan_service(spec)


## Work back from the end of this race, sharing tyre load when the line
## brakes under lateral force. The car can use full braking on a straight.
func _plan_service(spec: CarSpec) -> void:
	var n := path.count()
	if n < 2:
		return
	_service.resize(n)
	var ds := path.length / float(n - 1)
	var next := max_speed
	for i in range(n - 1, -1, -1):
		var k := absf(path.curvature[i])
		var limit := minf(max_speed, corner_speed(k))
		if _hairpins_only:
			# Existing cars keep their usual pedal map except on approach
			# to a turn tighter than a full 13 m radius.
			limit = minf(max_speed, sqrt(lat_accel_budget / k)) if k > 1.0 / 13.0 else max_speed
		if next < limit:
			var used := minf(1.0, k * next * next / spec.lateral_limit(next))
			var remaining := sqrt(1.0 - (1.0 - spec.trail_reserve * spec.trail_reserve) * used * used)
			var speed := entry_speed(next, ds * remaining)
			limit = minf(limit, speed)
		next = limit
		_service[i] = limit


func corner_speed(k: float) -> float:
	var budget := lat_accel_budget + tight_bend_extra_grip * smoothstep(0.01, 0.02, absf(k))
	var curvature := maxf(absf(k), 0.00001)
	if _grip_per_v2 == 0.0:
		return sqrt(budget / curvature)
	# Solve k*v² = base + gain*v². Above the car's downforce cap the
	# right side is constant, including on very shallow bends.
	var capped := budget + _grip_per_v2 * AERO_END_SQ
	if curvature * AERO_END_SQ <= capped:
		return sqrt(capped / curvature)
	return sqrt(budget / (curvature - _grip_per_v2))


## Integrate v dv / (a + b*v²) between the two speeds. Do not keep the
## extra high-speed braking force all the way into a hairpin.
func braking_distance(speed: float, target: float) -> float:
	if speed <= target:
		return 0.0
	var high := speed * speed
	var low := target * target
	if _brake_per_v2 == 0.0:
		return (high - low) / (2.0 * brake_decel)
	var capped := brake_decel + _brake_per_v2 * AERO_END_SQ
	if low >= AERO_END_SQ:
		return (high - low) / (2.0 * capped)
	var head := maxf(high - AERO_END_SQ, 0.0) / (2.0 * capped)
	var start := brake_decel + _brake_per_v2 * minf(high, AERO_END_SQ)
	var end := brake_decel + _brake_per_v2 * low
	return head + log(start / end) / (2.0 * _brake_per_v2)


## Inverse of braking_distance, shared by the speed board and racing line.
func entry_speed(target: float, metres: float) -> float:
	if metres <= 0.0:
		return target
	var low := target * target
	if _brake_per_v2 == 0.0:
		return sqrt(low + 2.0 * brake_decel * metres)
	var capped := brake_decel + _brake_per_v2 * AERO_END_SQ
	if low >= AERO_END_SQ:
		return sqrt(low + 2.0 * capped * metres)
	var end := brake_decel + _brake_per_v2 * low
	var until_cap := log(capped / end) / (2.0 * _brake_per_v2)
	if metres >= until_cap:
		return sqrt(AERO_END_SQ + 2.0 * capped * (metres - until_cap))
	return sqrt((end * exp(2.0 * _brake_per_v2 * metres) - brake_decel) / _brake_per_v2)


func allowed_speed(at: int, v: float) -> float:
	# Speed plan: tightest allowed speed over the braking horizon.
	var allowed := max_speed
	var horizon := int((v * v / (2.0 * brake_decel) + 25.0) / TrackPath.DS)
	for i in range(at, mini(at + horizon, path.count())):
		var k := absf(path.curvature[i])
		if k > 0.0:
			var dist := (i - at) * TrackPath.DS
			var corner_v := corner_speed(k)
			if corner_v < allowed:
				allowed = minf(allowed, entry_speed(corner_v, dist))
	return allowed


## Continuous pedal demand around the planned speed. AI opponents keep their own policy.
func assist_pedals(at: int, v: float) -> VehicleInputFrame:
	if _service.size() == path.count() and not _service.is_empty():
		# Begin squeezing before the target drops. Never skip a tight
		# apex or hold the exit speed down after the car has passed it.
		var target := max_speed
		var ahead := ceili(0.30 * v / TrackPath.DS)
		for i in range(at, mini(at + ahead + 1, _service.size())):
			target = minf(target, _service[i])
		# A later hairpin must not replace a tighter limit on the way to it.
		if target < max_speed - 0.01 and (not _hairpins_only or target < allowed_speed(at, v)):
			var delta := v - target
			return VehicleInputFrame.make(0.0, 1.0 - smoothstep(-1.4, 0.0, delta), clampf(delta / 1.5, 0.0, 1.0))
	var excess := v - allowed_speed(at, v)
	return VehicleInputFrame.make(0.0, 1.0 - smoothstep(-1.4, 0.6, excess), clampf(excess / 4.0, 0.0, 1.0))


## Point at the first upcoming bend that actually needs a lift at the current speed.
func corner_cue(at: int, v: float, finish: float) -> Dictionary:
	if v < 8.0:
		return {}
	var horizon := int((v * v / (2.0 * brake_decel) + 1.6 * v) / TrackPath.DS)
	for i in range(maxi(at + 1, 1), mini(at + horizon + 1, path.count())):
		var k := path.curvature[i]
		if is_zero_approx(k) or is_equal_approx(path.curvature[i - 1], k):
			continue
		var target := corner_speed(k)
		if target + 1.0 >= v or path.distance_at(i) >= finish:
			continue
		var dist := (i - at) * TrackPath.DS
		var braking := braking_distance(v, target)
		if dist > braking + 1.6 * v:
			continue
		return {"left": k > 0.0, "tight": absf(k) >= 0.02, "metres": roundi(dist),
			"lift": dist <= braking + 0.75 * v, "target": roundi(target * 3.6)}
	return {}
