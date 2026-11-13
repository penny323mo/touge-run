extends TestCase
## SPEC-M0-001 §5 + Master Plan §4.7 scenario tests on the pure CarDynamics model (T1).
## Uses the real tuning resource proto_a.tres.

var spec: CarSpec = load("res://game/resources/cars/proto_a.tres")


## Simulates `secs` seconds. `inp` maps t -> VehicleInputFrame. Returns final dict + per-step callback hook.
func sim(secs: float, dt: float, inp: Callable, start_speed: float = 0.0, probe: Callable = Callable()) -> Dictionary:
	var s := CarState.new()
	var vel := Vector2(0, -start_speed)  # heading 0 => forward = -Z
	s.v_fwd = start_speed
	var pos := Vector2.ZERO
	var t := 0.0
	var max_abs_beta := 0.0
	var max_abs_yaw := 0.0
	var states: Dictionary = {}
	var finite := true
	var n := roundi(secs / dt)
	for i in n:
		var f: VehicleInputFrame = inp.call(t)
		vel = CarDynamics.step_world_2d(s, spec, f, dt, vel)
		pos += vel * dt
		t += dt
		max_abs_beta = maxf(max_abs_beta, absf(s.slip_angle))
		max_abs_yaw = maxf(max_abs_yaw, absf(s.yaw_rate))
		states[CarState.Drift.keys()[s.drift_state]] = true
		finite = finite and s.is_finite_state()
		if probe.is_valid():
			probe.call(t, s)
	return {"state": s, "pos": pos, "vel": vel, "speed": vel.length(), "max_beta_deg": rad_to_deg(max_abs_beta),
		"max_yaw": max_abs_yaw, "states": states, "finite": finite, "heading": s.heading}


static func _f(steer: float, thr: float, brk: float, drift: bool = false) -> VehicleInputFrame:
	return VehicleInputFrame.make(steer, thr, brk, drift)


# 1. Straight-line acceleration + top speed bound.
func test_straight_acceleration_and_top_speed() -> void:
	var t100 := [-1.0]
	var r := sim(60.0, 1.0 / 60.0, func(_t: float) -> VehicleInputFrame: return _f(0, 1, 0), 0.0,
		func(t: float, s: CarState) -> void:
			if t100[0] < 0 and s.v_fwd >= 100.0 / 3.6: t100[0] = t)
	note("0-100 km/h: %.2f s, speed after 60 s: %.1f km/h" % [t100[0], r.speed * 3.6])
	check(t100[0] > 3.5 and t100[0] < 10.0, "0-100 km/h within 3.5..10 s")
	check(r.speed <= spec.max_speed * 1.001, "never exceeds max_speed on flat")
	check(r.speed >= spec.max_speed * 0.9, "approaches max_speed")
	check(absf(r.pos.x) < 0.01, "no sideways drift going straight")


# Coast-down: decelerates naturally, never reverses.
func test_coast_down_no_reverse() -> void:
	var min_v := [999.0]
	var r := sim(60.0, 1.0 / 60.0, func(_t: float) -> VehicleInputFrame: return _f(0, 0, 0), 30.0,
		func(_t: float, s: CarState) -> void: min_v[0] = minf(min_v[0], s.v_fwd))
	note("coast 108 km/h -> %.2f km/h after 60 s" % [r.speed * 3.6])
	check(min_v[0] >= 0.0, "coasting never goes backwards")
	check(r.speed < 30.0, "speed decays")


# 5 + 9. Braking: bounded decel, no instant reverse; reverse only after standstill hold.
func test_brake_then_reverse() -> void:
	var max_decel := [0.0]
	var prev := [100.0 / 3.6]
	var stop_t := [-1.0]
	var first_reverse_t := [-1.0]
	var r := sim(8.0, 1.0 / 60.0, func(_t: float) -> VehicleInputFrame: return _f(0, 0, 1), 100.0 / 3.6,
		func(t: float, s: CarState) -> void:
			if prev[0] > 1.0:  # below 1 m/s the standstill clamp snaps v to 0 (not a deceleration)
				max_decel[0] = maxf(max_decel[0], (prev[0] - s.v_fwd) * 60.0)
			prev[0] = s.v_fwd
			if stop_t[0] < 0 and absf(s.v_fwd) < 0.3: stop_t[0] = t
			if first_reverse_t[0] < 0 and s.v_fwd < -0.3: first_reverse_t[0] = t)
	note("100->0: %.2f s, max decel %.2f m/s², reverse began at %.2f s, final v %.2f m/s" % [stop_t[0], max_decel[0], first_reverse_t[0], r.state.v_fwd])
	check(max_decel[0] <= spec.brake_force + 2.5, "decel bounded by brake_force + drag/rolling")
	check(stop_t[0] > 1.8 and stop_t[0] < 4.0, "stops from 100 km/h in about 2.4 s")
	check(first_reverse_t[0] >= stop_t[0] + 0.25, "reverse only after standstill hold")
	check(r.state.v_fwd >= -spec.reverse_max_speed - 0.01 and r.state.v_fwd < -1.0, "reverses, capped")


# 2. Moderate steering at speed corners on grip: no slide, lateral accel within the tyre limit.
func test_partial_steer_corners_on_grip() -> void:
	for kmh: float in [50.0, 100.0, 150.0]:
		var r := sim(8.0, 1.0 / 60.0, func(_t: float) -> VehicleInputFrame: return _f(-0.45, 0.6, 0), kmh / 3.6)
		var lat_acc: float = r.state.v_fwd * absf(r.state.yaw_rate)
		note("%d km/h, 45%% steer: max slip %.1f°, lat acc %.1f m/s², state %s" % [kmh, r.max_beta_deg, lat_acc, CarState.Drift.keys()[r.state.drift_state]])
		check(not r.states.has("DRIFTING"), "%d km/h: partial steer never starts a drift" % kmh)
		check(r.max_beta_deg < spec.drift_enter_angle_deg, "%d km/h: no slide" % kmh)
		check(lat_acc <= spec.max_lateral_accel * 1.1, "%d km/h: lateral accel within grip limit" % kmh)


# 4. Touge-arcade behaviour: full steering at speed slides the car on its own, the slide is bounded
#    (never a spin), corners harder than grip, and ends by itself when the steering is released.
func test_full_steer_auto_drifts_and_releases() -> void:
	for kmh: float in [60.0, 100.0, 150.0]:
		var peak_lat := [0.0]
		var r := sim(6.0, 1.0 / 60.0, func(t: float) -> VehicleInputFrame:
			return _f(-1, 0.8, 0) if t < 3.0 else _f(0, 0.8, 0), kmh / 3.6,
			func(_t: float, st: CarState) -> void: peak_lat[0] = maxf(peak_lat[0], st.v_fwd * absf(st.yaw_rate)))
		note("%d km/h full steer 3 s then release: max slip %.1f°, peak lat acc %.1f m/s², end %s at %.0f km/h" % [kmh, r.max_beta_deg, peak_lat[0], CarState.Drift.keys()[r.state.drift_state], r.speed * 3.6])
		check(r.states.has("DRIFTING"), "%d km/h: full steer starts a drift without the handbrake" % kmh)
		check(r.max_beta_deg > 10.0, "%d km/h: visible slip angle" % kmh)
		check(r.max_beta_deg <= spec.max_slip_angle_deg + 8.0, "%d km/h: slip bounded (no spin)" % kmh)
		check(r.max_yaw <= spec.max_yaw_rate, "%d km/h: yaw clamp" % kmh)
		check(peak_lat[0] > spec.max_lateral_accel, "%d km/h: drifting corners harder than grip" % kmh)
		check(r.state.drift_state == CarState.Drift.GRIP and absf(rad_to_deg(r.state.slip_angle)) < 3.0, "%d km/h: straightens by itself after release" % kmh)
		check(r.speed * 3.6 > kmh * 0.75, "%d km/h: the drift keeps its speed (%.0f km/h)" % [kmh, r.speed * 3.6])


# Brake-tap entry (classic touge-arcade input): a short dab of brake while steering moderately.
func test_brake_tap_starts_a_drift() -> void:
	var r := sim(4.0, 1.0 / 60.0, func(t: float) -> VehicleInputFrame:
		if t < 0.25: return _f(-0.45, 0, 1)
		if t < 2.5: return _f(-0.45, 1, 0)
		return _f(0, 1, 0), 90.0 / 3.6)
	note("brake tap + 45%% steer at 90 km/h: max slip %.1f°, states %s" % [r.max_beta_deg, r.states.keys()])
	check(r.states.has("DRIFTING"), "brake tap while steering starts a drift")
	check(r.state.drift_state == CarState.Drift.GRIP, "recovers after release")


# 3. 180° hairpin at sensible entry speed: brake, turn, exit.
func test_hairpin_180() -> void:
	var r := sim(9.0, 1.0 / 60.0, func(t: float) -> VehicleInputFrame:
		if t < 1.2: return _f(0, 0, 1)        # brake from 90 km/h
		if t < 6.5: return _f(-1, 0.25, 0)    # left hairpin, light throttle
		return _f(0, 1, 0), 90.0 / 3.6)
	var turned := rad_to_deg(r.heading)
	note("hairpin: turned %.0f°, exit speed %.0f km/h, max slip %.1f°" % [turned, r.speed * 3.6, r.max_beta_deg])
	check(turned > 160.0, "completes ≥160° of rotation")
	check(r.finite, "state finite")


# 6. Drift: initiate with handbrake, sustain, countersteer to recover.
func test_drift_initiate_sustain_recover() -> void:
	var timeline: Array = []
	var r := sim(8.0, 1.0 / 60.0, func(t: float) -> VehicleInputFrame:
		if t < 0.4: return _f(-1, 1, 0, true)    # flick + handbrake
		if t < 3.0: return _f(-0.6, 1, 0)        # hold slide with throttle
		if t < 4.2: return _f(0.7, 0.5, 0)       # countersteer
		return _f(0, 0.6, 0), 80.0 / 3.6,
		func(t: float, s: CarState) -> void:
			if absf(fmod(t, 0.5)) < 1.0 / 60.0: timeline.append("%.1fs:%s/%.0f°/%.0fkmh" % [t, CarState.Drift.keys()[s.drift_state], rad_to_deg(s.slip_angle), s.speed() * 3.6]))
	note("timeline " + " ".join(timeline))
	check(r.states.has("INITIATING") and r.states.has("DRIFTING"), "reached DRIFTING via INITIATING")
	check(r.max_beta_deg >= 15.0, "meaningful slip angle (≥15°), got %.1f" % r.max_beta_deg)
	check(r.max_beta_deg <= spec.max_slip_angle_deg + 5.0, "slip capped near max_slip_angle")
	check(r.state.drift_state == CarState.Drift.GRIP, "recovered to GRIP after countersteer")
	check(absf(rad_to_deg(r.state.slip_angle)) < 3.0, "slip ~0 after recovery")
	check(r.speed * 3.6 > 30.0, "drift does not kill all speed (%.0f km/h)" % (r.speed * 3.6))


# Continuous S-bends on moderate steering: stays on grip.
func test_s_bends_stay_stable() -> void:
	var r := sim(20.0, 1.0 / 60.0, func(t: float) -> VehicleInputFrame:
		return _f(0.45 if fmod(t, 3.0) < 1.5 else -0.45, 0.7, 0), 70.0 / 3.6)
	note("S-bends: max slip %.1f°, max yaw %.2f" % [r.max_beta_deg, r.max_yaw])
	check(r.max_beta_deg < 15.0, "no unintended slide in S-bends")
	check(r.finite, "finite")


# Anti-spin fuzz: 120 s of hostile random input never produces runaway yaw/slip or NaN.
func test_no_infinite_spin_fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var cur := [_f(0, 1, 0)]
	var r := sim(120.0, 1.0 / 60.0, func(_t: float) -> VehicleInputFrame:
		if rng.randf() < 0.05:
			cur[0] = _f(rng.randf_range(-1, 1), rng.randf(), rng.randf() * 0.3, rng.randf() < 0.3)
		return cur[0], 25.0)
	note("fuzz: max slip %.1f°, max yaw %.2f rad/s" % [r.max_beta_deg, r.max_yaw])
	check(r.finite, "finite throughout")
	check(r.max_yaw <= spec.max_yaw_rate + 1e-4, "yaw never exceeds clamp")
	check(r.max_beta_deg <= spec.max_slip_angle_deg + 8.0, "slip bounded")


# 10 / AC-004. Same inputs at 30 / 60 / 120 Hz give near-identical outcomes.
func test_timestep_independence() -> void:
	var script := func(t: float) -> VehicleInputFrame:
		if t < 3.0: return _f(0, 1, 0)
		if t < 3.4: return _f(-1, 1, 0, true)
		if t < 6.0: return _f(-0.6, 1, 0)
		if t < 7.0: return _f(0.6, 0.5, 0)
		return _f(0, 1, 0)
	var out: Dictionary = {}
	for hz: int in [30, 60, 120]:
		out[hz] = sim(10.0, 1.0 / hz, script)
	var ref: Dictionary = out[60]
	var dist := (ref.pos as Vector2).length()
	for hz: int in [30, 120]:
		var o: Dictionary = out[hz]
		var dpos := ((o.pos as Vector2) - (ref.pos as Vector2)).length()
		note("%d Hz vs 60 Hz: Δpos %.2f m (%.1f%% of %.0f m), Δheading %.1f°, Δspeed %.2f km/h, max slip %.1f° vs %.1f°" % [hz, dpos, dpos / dist * 100.0, dist, rad_to_deg(absf(o.heading - ref.heading)), absf(o.speed - ref.speed) * 3.6, o.max_beta_deg, ref.max_beta_deg])
		check(dpos / dist < 0.05, "%d Hz final position within 5%% of path length" % hz)
		check(absf(o.heading - ref.heading) < deg_to_rad(10.0), "%d Hz heading within 10°" % hz)
		check(o.states.has("DRIFTING") == ref.states.has("DRIFTING"), "%d Hz same drift outcome" % hz)


# Weight transfer: lifting off the throttle lets the car turn harder than at full throttle.
func test_lift_off_tightens_the_line() -> void:
	var yaw := {"full": 0.0, "lift": 0.0, "brake": 0.0}
	for mode: String in yaw:
		var st := CarState.new()
		st.v_fwd = 33.0
		for i in 60:
			st.v_fwd = 33.0                                     # hold the speed: compare the limit only
			CarDynamics.step(st, spec, VehicleInputFrame.make(0.5, 1.0 if mode == "full" else 0.0, 0.3 if mode == "brake" else 0.0), 1.0 / 60.0)
			check(st.drift_state == CarState.Drift.GRIP or mode == "brake", "%s stays in grip" % mode)
		yaw[mode] = absf(st.yaw_rate)
	note("yaw at 119 km/h: full %.3f, lift %.3f, trail-brake %.3f rad/s" % [yaw["full"], yaw["lift"], yaw["brake"]])
	check(yaw["lift"] > yaw["full"] * 1.08, "lifting off turns in harder")
	near(yaw["full"], spec.max_lateral_accel / 33.0, 0.02, "full throttle keeps the plain limit")


# A held slide that ends cleanly earns an exit boost; a short flick does not; braking spends it.
func test_drift_exit_boost() -> void:
	var boost := [0.0]
	var probe := func(_t: float, s: CarState) -> void: boost[0] = maxf(boost[0], s.boost_time)
	var held := func(t: float) -> VehicleInputFrame: return VehicleInputFrame.make(1.0 if t < 2.2 else 0.0, 1.0, 0.0)
	sim(3.2, 1.0 / 60.0, held, 30.0, probe)
	check(boost[0] > 0.4, "held slide earns a boost (%.2f s)" % boost[0])
	check(boost[0] <= spec.drift_boost_max_time + 0.001, "boost is capped")
	boost[0] = 0.0
	var flick := func(t: float) -> VehicleInputFrame: return VehicleInputFrame.make(1.0 if t < 0.45 else 0.0, 1.0, 0.0)
	sim(2.0, 1.0 / 60.0, flick, 30.0, probe)
	check(boost[0] == 0.0, "a short flick earns nothing (%.2f)" % boost[0])
	# boosted exit is faster than the same exit without the boost
	var st := CarState.new()
	st.v_fwd = 25.0
	var plain := CarState.new()
	plain.v_fwd = 25.0
	st.boost_time = 1.0
	for i in 60:
		CarDynamics.step(st, spec, VehicleInputFrame.make(0, 1, 0), 1.0 / 60.0)
		CarDynamics.step(plain, spec, VehicleInputFrame.make(0, 1, 0), 1.0 / 60.0)
	check(st.v_fwd > plain.v_fwd + 0.8, "boost adds speed (%.1f vs %.1f m/s after 1 s)" % [st.v_fwd, plain.v_fwd])
	st.boost_time = 1.0
	CarDynamics.step(st, spec, VehicleInputFrame.make(0, 0, 1), 1.0 / 60.0)
	check(st.boost_time == 0.0, "braking cancels the boost")
