extends RefCounted
## SI units. The powered fleet simulates wheel thrust, gear changes, tyre load
## and road resistance. Classic vehicles keep their original acceleration curve.

const GRAVITY := 9.81
const REAR_PEDAL := 0.29
const UPSHIFT := 0.986
const DOWNSHIFT := 0.83


## Positive roll points the rider left. The rider must pass through upright
## between bends. Direct steering takes over at walking speed.
static func bank(s: CarState, spec: CarSpec, demand: float, dt: float) -> float:
	var v := maxf(s.v_fwd, 0.0)
	var weight := smoothstep(1.25, 6.5, v)
	var goal := clampf(atan(demand * v / GRAVITY), -spec.lean_limit, spec.lean_limit) * weight
	s.lean_angle = move_toward(s.lean_angle, goal, spec.lean_rate * dt)
	var from_tyre := tan(s.lean_angle) * GRAVITY / maxf(v, 1.25)
	return lerpf(demand, from_tyre, weight)


## Redline road speeds define the ratios. Hysteresis prevents hunting on
## shallow grades. A running start or a reset can skip several gears at once.
static func _select(s: CarState, spec: CarSpec, v: float, dt: float, stop: float) -> float:
	var bands := spec.transmission
	s.shift_left = maxf(0.0, s.shift_left - dt)
	if v < -stop:
		s.gear = -1
		s.shift_left = 0.0
		s.rpm = lerpf(spec.idle_rpm, 0.54 * spec.redline_rpm, minf(1.0, -v / spec.reverse_max_speed))
		return 0.0
	s.gear = clampi(s.gear, 1, bands.size())
	var gear := s.gear
	while gear < bands.size() and v >= bands[gear - 1] * UPSHIFT:
		gear += 1
	while gear > 1 and v < bands[gear - 2] * DOWNSHIFT:
		gear -= 1
	if gear != s.gear:
		s.shift_left = spec.shift_time
		s.gear = gear
	var ratio := maxf(0.0, v) / bands[gear - 1]
	s.rpm = clampf(ratio * spec.redline_rpm, spec.idle_rpm, spec.redline_rpm)
	return ratio


## Forward load transfer favours the front brake. The second input only
## applies rear brake. It cannot increase total braking past the tyre budget.
static func _bike_brake(s: CarState, input: VehicleInputFrame, capacity: float) -> float:
	var command := input.brake
	var pedal := REAR_PEDAL if input.drift else 0.0
	var load := clampf(0.49 + 0.30 * (command + pedal), 0.49, 0.82)
	s.front_brake = command * capacity * load
	s.rear_brake = minf(1.0 - load, command * (1.0 - load) + pedal) * capacity
	return s.front_brake + s.rear_brake


## Constant torque below the power band. The clutch allows a traction-limited
## launch, including the kart's single tall gear. Shifts soften wheel torque.
static func _thrust(s: CarState, spec: CarSpec, reserve: float) -> float:
	if spec.engine_accel <= 0.0 or spec.power_w_kg <= 0.0:
		return 0.0
	var band_start := spec.transmission[s.gear - 1] * 0.72
	if s.gear == 1:
		band_start = minf(band_start, spec.power_w_kg / spec.engine_accel)
	var available := spec.power_w_kg / maxf(s.v_fwd, band_start)
	var drive := minf(available, spec.engine_accel * reserve)
	if s.shift_left > 0.0:
		drive *= 0.21
	if s.boost_time > 0.0:
		drive *= spec.drift_boost_accel
	return drive


static func advance(s: CarState, spec: CarSpec, input: VehicleInputFrame, dt: float,
		slope: float, stop: float, hold: float, park: float) -> void:
	var v := s.v_fwd
	var ratio := _select(s, spec, v, dt, stop)
	s.stopped_time = s.stopped_time + dt if absf(v) < stop else 0.0
	s.boost_time = maxf(0.0, s.boost_time - dt) if spec.can_drift and not input.drift and input.brake <= 0.0 else 0.0
	s.front_brake = 0.0
	s.rear_brake = 0.0

	# Lateral load leaves a fraction of grip for each pedal. At full lock
	# drive falls to 40%. Braking reserve depends on the front axle and tyre
	# setup. A kart's locked axle scrubs speed even off the pedals.
	var demand := clampf(absf(s.yaw_rate * v) / spec.lateral_limit(absf(v)), 0.0, 1.0)
	var squeeze := demand * demand
	var reserve := sqrt(maxf(0.0, 1.0 - 0.84 * squeeze))
	var resistance := spec.drag * v * v + spec.rolling_resistance + spec.corner_drag * squeeze
	var trail := sqrt(maxf(0.0, 1.0 - (1.0 - spec.trail_reserve * spec.trail_reserve) * squeeze))
	var brake := spec.service_limit(absf(v)) * trail
	var drive := 0.0
	if v >= -stop:
		if input.throttle > 0.0 and ratio < 1.025:
			drive = input.throttle * _thrust(s, spec, reserve)
		elif v > stop:
			resistance += spec.engine_braking * minf(ratio, 1.0)
		if input.brake > 0.0 and v <= stop and input.throttle <= 0.0 and s.stopped_time >= hold:
			drive = -spec.reverse_accel * input.brake
		elif spec.two_wheeler:
			resistance += _bike_brake(s, input, brake)
		else:
			resistance += input.brake * brake
	else:
		resistance += spec.brake_force * input.throttle
		if input.brake > 0.0 and v > -spec.reverse_max_speed:
			drive = -spec.reverse_accel * input.brake
	if input.drift and spec.can_drift:
		resistance += spec.handbrake_decel
	v = move_toward(v + (drive + slope) * dt, 0.0, resistance * dt)
	if absf(v) < stop and input.throttle <= 0.0 and drive == 0.0 and absf(slope) < park:
		v = 0.0
	s.v_fwd = clampf(v, -spec.reverse_max_speed, spec.max_speed * spec.overspeed_cap)
