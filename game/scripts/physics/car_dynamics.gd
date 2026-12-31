class_name CarDynamics
extends RefCounted
## Pure planar simcade car model (ADR-PHY-001 candidate "A: kinematic-arcade").
## No engine nodes: deterministic, unit-testable, identical in editor / headless / web.
##
## Model per tick:
##   1. steer angle slews toward input, max angle shrinks with speed
##   2. drift state machine GRIP -> INITIATING -> DRIFTING -> RECOVERY
##   3. yaw rate converges to a bicycle-model target, capped by lateral-accel limits and max_yaw_rate
##   4. velocity direction relaxes toward heading at rate `grip` (slip angle decays) with speed scrub
##   5. longitudinal engine / brake / reverse / drag / rolling / slope
## All relaxations use exp(-k·dt) so results converge as dt changes (AC-004).

const Powertrain := preload("res://game/scripts/physics/race_powertrain.gd")

const STOP_SPEED := 0.3        ## m/s considered standstill
const REVERSE_HOLD := 0.3      ## s at standstill before brake turns into reverse
const PARK_HOLD_SLOPE := 1.5   ## m/s² slope accel below which a stopped car stays parked


static func step(s: CarState, spec: CarSpec, input: VehicleInputFrame, dt: float,
		on_ground: bool = true, slope_accel: float = 0.0, assist_yaw: float = 0.0,
		yaw_limit: Vector2 = Vector2(-INF, INF)) -> void:
	if dt <= 0.0:
		return
	s.state_time += dt
	var steer_cmd := -input.steer  # + = left
	var reference := spec.steering_reference if spec.steering_reference > 0.0 else spec.max_speed
	var speed_ratio := clampf(absf(s.v_fwd) / reference, 0.0, 1.0)

	# 1. Steering slew with speed-sensitive limit.
	var limit := lerpf(spec.steering_limit, spec.steering_limit_high_speed, speed_ratio)
	var wheel_cmd := steer_cmd
	if spec.rack_gain > 0.0:
		# Quicker rack near walking speed. An intermediate input needs to turn a
		# long car in a hairpin, while full lock and motorway feel stay unchanged.
		var boost := spec.rack_gain * (1.0 - smoothstep(10.0, 20.0, absf(s.v_fwd)))
		wheel_cmd += steer_cmd * (1.0 - absf(steer_cmd)) * boost
	s.steer_angle = move_toward(s.steer_angle, wheel_cmd * limit, spec.steering_response * dt)
	s.steer_angle = clampf(s.steer_angle, -limit, limit)

	if not on_ground:
		# Airborne: no traction, yaw slowly damps.
		s.yaw_rate *= exp(-1.5 * dt)
		s.heading += s.yaw_rate * dt
		return

	var speed := s.speed()
	var beta := 0.0
	if speed > 1.0 and s.v_fwd > 0.5:
		beta = atan2(s.v_lat, s.v_fwd)
	s.slip_angle = beta

	# 2. Drift state machine.
	if spec.can_drift:
		_update_drift_state(s, spec, input, steer_cmd, beta, dt)
	else:
		s.drift_state = CarState.Drift.GRIP
		s.boost_time = 0.0
	var drifting := s.drift_state == CarState.Drift.DRIFTING or s.drift_state == CarState.Drift.INITIATING
	var grip := _grip(s, spec, input, steer_cmd, beta)
	s.grip_now = grip

	# 3. Yaw.
	var v_abs := maxf(absf(s.v_fwd), 0.5)
	# assist_yaw = the share of the road's bend the car takes by itself (ArcadeCar supplies it).
	var r_target := s.v_fwd / spec.wheelbase * tan(s.steer_angle) + assist_yaw
	if drifting:
		r_target *= spec.drift_steer_gain
		var dcap := spec.drift_max_lateral_accel / v_abs
		r_target = clampf(r_target, -dcap, dcap)
	else:
		# Weight transfer, arcade style: off the throttle the nose bites and the car turns in harder;
		# trail braking adds a little more. At full throttle the limit is the plain one.
		var turn_in := (1.0 - input.throttle) * spec.lift_turn_in + input.brake * spec.brake_turn_in
		var gcap := spec.lateral_limit(speed) * (1.0 + turn_in) / v_abs
		r_target = clampf(r_target, -gcap, gcap)
	# Optional road-aware limit (x = most negative, y = most positive yaw rate) from the host.
	r_target = clampf(r_target, yaw_limit.x, yaw_limit.y)
	if spec.two_wheeler:
		r_target = clampf(Powertrain.bank(s, spec, r_target, dt), yaw_limit.x, yaw_limit.y)
	var max_slip := deg_to_rad(spec.max_slip_angle_deg)
	if absf(beta) > max_slip * 0.8 and signf(r_target) == signf(beta):
		# Anti-spin: near the slip cap, yaw may not push the slide further.
		r_target *= clampf((max_slip - absf(beta)) / (max_slip * 0.2), 0.0, 1.0)
	s.yaw_rate += (r_target - s.yaw_rate) * (1.0 - exp(-spec.yaw_response * dt))
	s.yaw_rate = clampf(s.yaw_rate, -spec.max_yaw_rate, spec.max_yaw_rate)
	s.heading += s.yaw_rate * dt

	# 4. Lateral: velocity direction relaxes toward heading (forward motion only).
	if s.v_fwd > 0.5 and speed > 1.0:
		var new_beta := beta * exp(-grip * dt)
		var scrub := spec.drift_scrub if drifting else spec.grip_scrub
		var new_speed := speed * maxf(1.0 - scrub * absf(beta - new_beta), 0.0)
		s.v_fwd = new_speed * cos(new_beta)
		s.v_lat = new_speed * sin(new_beta)
	else:
		s.v_lat *= exp(-2.0 * spec.normal_grip * dt)

	# 5. Longitudinal.
	if not spec.transmission.is_empty():
		Powertrain.advance(s, spec, input, dt, slope_accel, STOP_SPEED, REVERSE_HOLD, PARK_HOLD_SLOPE)
	else:
		_longitudinal(s, spec, input, dt, slope_accel)


static func _update_drift_state(s: CarState, spec: CarSpec, input: VehicleInputFrame,
		steer_cmd: float, beta: float, dt: float) -> void:
	var enter := deg_to_rad(spec.drift_enter_angle_deg)
	var exit := deg_to_rad(spec.drift_exit_angle_deg)
	var fast := s.v_fwd > spec.drift_min_speed
	# Three ways in (touge-arcade style): handbrake + steer, a brake tap while steering, or simply
	# pushing the steering further than the tyres can follow at this speed.
	var by_button := input.drift and absf(steer_cmd) > 0.2 and fast
	var by_brake := spec.auto_drift and input.brake > 0.3 and absf(steer_cmd) > spec.brake_drift_steer and fast
	var by_steer := spec.auto_drift and absf(steer_cmd) > spec.auto_drift_steer and fast
	var can_start := by_button or by_brake or by_steer
	var kick := spec.handbrake_effect * (0.5 if by_button else 0.32)
	match s.drift_state:
		CarState.Drift.GRIP:
			if can_start:
				_set_state(s, CarState.Drift.INITIATING)
				s.yaw_rate += signf(steer_cmd) * kick
			elif absf(beta) > enter and fast:
				_set_state(s, CarState.Drift.DRIFTING)
		CarState.Drift.INITIATING:
			if absf(beta) >= enter:
				_set_state(s, CarState.Drift.DRIFTING)
			elif s.state_time > spec.initiate_timeout:
				_set_state(s, CarState.Drift.RECOVERY)
		CarState.Drift.DRIFTING:
			# The slide ends when it has straightened out, or as soon as the driver lets the steering go:
			# the car then gathers itself up (RECOVERY) without needing manual counter-steer.
			var settling := absf(beta) < exit or (absf(steer_cmd) < spec.release_steer and not input.drift)
			s.low_slip_time = s.low_slip_time + dt if settling else 0.0
			if s.low_slip_time > 0.16 or s.v_fwd < spec.drift_min_speed * 0.6:
				# A slide held long enough and ended cleanly pays back some of the speed it scrubbed.
				if s.low_slip_time > 0.16 and s.state_time >= spec.drift_boost_min_slide:
					s.boost_time = minf(s.state_time * 0.7, spec.drift_boost_max_time)
				_set_state(s, CarState.Drift.RECOVERY)
		CarState.Drift.RECOVERY:
			if can_start and s.state_time > 0.12:
				_set_state(s, CarState.Drift.INITIATING)
				s.yaw_rate += signf(steer_cmd) * kick
			elif s.state_time >= spec.recovery_time and absf(beta) < enter:
				_set_state(s, CarState.Drift.GRIP)


static func _set_state(s: CarState, st: int) -> void:
	s.drift_state = st
	s.state_time = 0.0
	s.low_slip_time = 0.0


static func _grip(s: CarState, spec: CarSpec, input: VehicleInputFrame, steer_cmd: float, beta: float) -> float:
	var g := spec.normal_grip
	match s.drift_state:
		CarState.Drift.INITIATING:
			g = spec.drift_grip * 0.8
		CarState.Drift.DRIFTING:
			g = spec.drift_grip * lerpf(spec.lift_off_grip_multiplier, 1.0, input.throttle)
			var countersteer := maxf(0.0, -steer_cmd * signf(beta))
			g *= 1.0 + spec.countersteer_grip_gain * countersteer
		CarState.Drift.RECOVERY:
			g = lerpf(spec.drift_grip, spec.normal_grip, clampf(s.state_time / spec.recovery_time, 0.0, 1.0))
	if s.drift_state != CarState.Drift.GRIP:
		var max_slip := deg_to_rad(spec.max_slip_angle_deg)
		var t := smoothstep(max_slip * 0.75, max_slip, absf(beta))
		g = lerpf(g, spec.normal_grip, t)
	return g


static func _longitudinal(s: CarState, spec: CarSpec, input: VehicleInputFrame, dt: float, slope_accel: float) -> void:
	var v := s.v_fwd
	s.boost_time = maxf(0.0, s.boost_time - dt)
	if input.brake > 0.0 or input.drift:
		s.boost_time = 0.0                    # braking or starting another slide spends it
	if absf(v) < STOP_SPEED:
		s.stopped_time += dt
	else:
		s.stopped_time = 0.0

	var drive := 0.0   # signed accel
	var resist := 0.0  # decel magnitude toward zero, never overshoots
	if v >= -STOP_SPEED:
		if input.throttle > 0.0:
			drive += spec.engine_accel * input.throttle * spec.accel_multiplier(maxf(v, 0.0) / spec.max_speed) * (spec.drift_boost_accel if s.boost_time > 0.0 else 1.0)
		if input.brake > 0.0:
			if v > STOP_SPEED or input.throttle > 0.0 or s.stopped_time < REVERSE_HOLD:
				resist += spec.brake_force * input.brake
			else:
				drive -= spec.reverse_accel * input.brake
	else:
		if input.throttle > 0.0:
			resist += spec.brake_force * input.throttle
		if input.brake > 0.0 and v > -spec.reverse_max_speed:
			drive -= spec.reverse_accel * input.brake
	if input.drift:
		resist += spec.handbrake_decel
	resist += spec.drag * v * v + spec.rolling_resistance

	v += (drive + slope_accel) * dt
	v = move_toward(v, 0.0, resist * dt)

	# Parking hold: a stopped car without throttle doesn't creep on gentle slopes.
	if absf(v) < STOP_SPEED and input.throttle == 0.0 and drive == 0.0 and absf(slope_accel) < PARK_HOLD_SLOPE:
		v = 0.0
	v = clampf(v, -spec.reverse_max_speed, spec.max_speed * spec.overspeed_cap)
	s.v_fwd = v


## 2D world integrator used by tests and by the B02 experiment harness.
## Returns the new world-space planar velocity (x = right at heading 0, y = forward at heading 0
## expressed in world XZ as Vector2(x, z)).
static func step_world_2d(s: CarState, spec: CarSpec, input: VehicleInputFrame, dt: float,
		world_vel: Vector2) -> Vector2:
	var fwd := Vector2(-sin(s.heading), -cos(s.heading))
	var right := Vector2(cos(s.heading), -sin(s.heading))
	s.v_fwd = world_vel.dot(fwd)
	s.v_lat = world_vel.dot(right)
	step(s, spec, input, dt, true, 0.0)
	return fwd * s.v_fwd + right * s.v_lat
