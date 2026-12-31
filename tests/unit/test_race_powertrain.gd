extends TestCase
## Short regression checks. The measured 30/60/120 Hz sweep and full track
## drive are kept separate from the normal unit suite.
const LEGACY := ["gt", "coupe", "muscle", "sedan", "tofu", "hyper", "pod", "liner"]
const ADDED := ["sprint", "roadster", "apex", "vector", "kart", "formula", "grandprix", "moto"]
const DT := 1.0 / 60.0


func test_g01_catalog_entry_identity() -> void:
	var ids := []
	var bodies := []
	for def: Dictionary in CarCatalog.all():
		ids.append(def.id)
		bodies.append(def.body)
	check(ids == LEGACY + ADDED, "stable first eight and unique expansion slots")
	for def: Dictionary in CarCatalog.classics():
		var spec := CarCatalog.make_spec(def)
		check(spec.transmission.is_empty() and spec.acceleration_curve != null, def.id + " keeps its curve")
	for def: Dictionary in CarCatalog.expansion():
		var spec := CarCatalog.make_spec(def)
		check(def.body == def.id and bodies.count(def.id) == 1, def.id + " dedicated shell")
		check(spec.wheel_kw > 0.0 and spec.mass_estimate > 0.0, def.id + " power and mass")
		check(not spec.transmission.is_empty() and spec.transmission[-1] > spec.max_speed, def.id + " top gear has headroom")
		check((CarCatalog.stats(def).DRIFT > 0.0) == spec.can_drift, def.id + " no drift rating for grip-only vehicles")


func test_g02_g03_launch_and_gears() -> void:
	var gas := VehicleInputFrame.make(0.0, 1.0, 0.0)
	for def: Dictionary in CarCatalog.expansion():
		var spec := CarCatalog.make_spec(def)
		var s := CarState.new()
		var t100 := 0.0
		var shifts := 0
		var sequential := true
		for tick in 60 * 40:
			var gear := s.gear
			var rpm := s.rpm
			CarDynamics.step(s, spec, gas, DT)
			if gear != s.gear:
				shifts += 1
				sequential = sequential and gear + 1 == s.gear and s.rpm < rpm and s.shift_left > 0.0
			if t100 == 0.0 and s.v_fwd >= 100.0 / 3.6:
				t100 = (tick + 1) * DT
		check(sequential and shifts == spec.transmission.size() - 1, def.id + " reaches each gear exactly once")
		check(t100 > 0.0 and t100 < 8.0 and s.v_fwd > spec.max_speed * 0.9, def.id + " reaches cruising speed")
		check(s.v_fwd < spec.max_speed * spec.overspeed_cap, def.id + " never drives against a hard clamp")
		if def.id == "apex":
			check(t100 >= 3.3 and t100 <= 3.7, "GT sprint")
		if def.id == "kart":
			check(shifts == 0, "kart has a single gear")


func test_g04_downforce_and_steering_scale() -> void:
	for id: String in ["formula", "grandprix"]:
		var def := CarCatalog.get_def(id)
		var spec := CarCatalog.make_spec(def)
		var wet := CarCatalog.make_spec(def, 0.86)
		check(spec.lateral_limit(60.0) > spec.lateral_limit(20.0) + 3.0, id + " grip builds at speed")
		check(spec.service_limit(60.0) > spec.service_limit(20.0) + 1.0, id + " braking builds at speed")
		near(wet.lateral_limit(60.0), 0.86 * spec.lateral_limit(60.0), 0.001, id + " wet aero budget")
		var angles := []
		for scale: float in [1.0, 1.3]:
			var test := CarCatalog.make_spec(def)
			test.max_speed *= scale
			var s := CarState.new()
			for i in 30:
				s.v_fwd = 39.0
				CarDynamics.step(s, test, VehicleInputFrame.make(0.25, 0.0, 0.0), DT)
			angles.append(s.steer_angle)
		near(angles[0], angles[1], 0.0001, id + " gearing cannot rescale steering")


func test_g05_g06_no_accidental_reverse_or_boost() -> void:
	for def: Dictionary in CarCatalog.expansion():
		var spec := CarCatalog.make_spec(def)
		var s := CarState.new()
		var brake := VehicleInputFrame.make(0.0, 0.0, 1.0)
		s.v_fwd = 25.0
		for i in 360:
			CarDynamics.step(s, spec, brake, DT)
			if s.v_fwd <= 0.0:
				break
		check(s.v_fwd == 0.0 and s.gear == 1, def.id + " stops before reversing")
		for i in 90:
			CarDynamics.step(s, spec, brake, DT)
		check(s.gear == -1 and s.v_fwd < 0.0 and s.v_fwd >= -spec.reverse_max_speed, def.id + " controlled reverse")
		s.reset()
		check(s.gear == 1 and s.shift_left == 0.0 and s.rpm == 0.0, def.id + " reset gearbox")
		s.v_fwd = 23.0
		s.v_lat = 7.0
		s.boost_time = 1.5
		CarDynamics.step(s, spec, VehicleInputFrame.make(1.0, 1.0, 0.0, true), DT)
		check((s.drift_state != CarState.Drift.GRIP) == spec.can_drift, def.id + " respects drift capability")
		check(s.boost_time == 0.0, def.id + " no residual boost")


func test_g07_bike_transitions_and_rear_pedal() -> void:
	var spec := CarCatalog.make_spec(CarCatalog.get_def("moto"))
	var s := CarState.new()
	var left := VehicleInputFrame.make(-1.0, 1.0, 0.0)
	for i in 45:
		s.v_fwd = 24.0
		CarDynamics.step(s, spec, left, DT)
	var lean := s.lean_angle
	CarDynamics.step(s, spec, VehicleInputFrame.make(1.0, 0.0, 1.0), DT)
	check(lean > 0.5 and lean <= spec.lean_limit and absf(lean - s.lean_angle) <= spec.lean_rate * DT + 0.0001, "bounded lean and switch")
	check(s.front_brake > s.rear_brake and s.rear_brake > 0.0, "service pedal transfers load to front")
	CarDynamics.step(s, spec, VehicleInputFrame.make(0.0, 0.0, 0.0, true), DT)
	check(s.front_brake == 0.0 and s.rear_brake > 0.0, "independent rear pedal")
	s.reset()
	check(s.lean_angle == 0.0 and s.front_brake == 0.0 and s.rear_brake == 0.0, "no attitude carried into retry")


func test_assist_speed_solves_the_same_grip_limit_as_the_car() -> void:
	var road := TrackPath.from_segments([["S", 460.0, 0.0], ["R", 120.0, 90.0, 0.0]])
	var plan := PathDriver.new(road)
	for id in ["grandprix", "formula", "vector", "apex"]:
		for surface in [1.0, 0.86]:
			var spec := CarCatalog.make_spec(CarCatalog.get_def(id), surface)
			plan.configure_assist(spec)
			for radius: float in [8.0, 35.0, 120.0, 250.0, 520.0, 1200.0]:
				var target := plan.corner_speed(-1.0 / radius)
				var actual := target * target / radius
				var budget := spec.lateral_limit(target) * 0.95
				check(is_finite(target) and absf(actual - budget) < 0.0001, "%s grip at R%.0f" % [id, radius])
				check(plan.corner_speed(1.0 / radius) == target, "same speed in either direction")


func test_line_and_assist_allow_a_fast_sweeper_only_when_there_is_grip() -> void:
	var road := TrackPath.from_segments([["S", 460.0, 0.0], ["R", 120.0, 90.0, 0.0]])
	var def := CarCatalog.get_def("grandprix")
	var plan := PathDriver.new(road)
	var speed := 180.0 / 3.6
	var near := road.index_at(456.0)
	plan.configure_assist(CarCatalog.make_spec(def))
	check(plan.corner_cue(near, speed, road.length).is_empty(), "aero holds a dry 120 m turn at 180 km/h")
	check(plan.assist_pedals(near, speed).brake == 0.0, "no brake on a safe approach")
	plan.configure_assist(CarCatalog.make_spec(def, 0.67))
	var cue := plan.corner_cue(near, speed, road.length)
	check(not cue.is_empty() and cue.get("lift", false), "low-grip turn needs a lift")
	check(plan.assist_pedals(near, speed).brake > 0.9 and RacingLine.pressure(plan, near, speed, cue) > 0.9, "red line and brakes agree")
	plan.configure_assist(CarCatalog.make_spec(CarCatalog.get_def("gt")))
	check(is_equal_approx(plan.corner_speed(1.0 / 120.0), sqrt(plan.lat_accel_budget * 120.0)), "changing back to a classic clears downforce")


func test_brake_map_matches_integrated_service_force_across_the_speed_cap() -> void:
	var road := TrackPath.from_segments([["S", 480.0, 0.0]])
	var plan := PathDriver.new(road)
	for id in ["gt", "apex", "vector", "formula", "grandprix"]:
		for surface in [1.0, 0.86]:
			var spec := CarCatalog.make_spec(CarCatalog.get_def(id), surface)
			plan.configure_assist(spec)
			for pair: Vector2 in [Vector2(45.0, 12.0), Vector2(76.0, 39.0), Vector2(94.0, 42.0), Vector2(97.0, 90.0)]:
				# Independent midpoint integration of dx = v dv / a(v).
				var dx := 0.0
				var step := (pair.x - pair.y) / 128.0
				for i in 128:
					var speed := pair.y + (i + 0.5) * step
					dx += step * speed / (0.85 * spec.service_limit(speed))
				var actual := plan.braking_distance(pair.x, pair.y)
				check(is_finite(actual) and absf(actual - dx) < 0.01, "%s braking %.1f to %.1f" % [id, pair.x, pair.y])
				check(absf(plan.entry_speed(pair.y, actual) - pair.x) < 0.0001, "inverse returns the same speed")
				check(plan.braking_distance(pair.y, pair.x) == 0.0 and plan.entry_speed(pair.y, 0.0) == pair.y, "no braking required")


func test_inner_guard_only_catches_a_dangerous_inward_input() -> void:
	var def := CarCatalog.get_def("grandprix")
	var car := ArcadeCar.new()
	car.spec = CarCatalog.make_spec(def)
	car.look = CarCatalog.look(def, 0)
	(Engine.get_main_loop() as SceneTree).root.add_child(car)
	car.set_physics_process(false)
	var open := Vector2(-INF, INF)
	for turn in ["L", "R"]:
		var road := TrackPath.from_segments([[turn, 165.0, 90.0, 0.0]])
		var i := road.index_at(38.0)
		var side := -signf(road.curvature[i])
		car.assist_path = road
		car._assist_idx = i
		car.spec.assist_strength = ControlPrefs.MID_ASSIST_STRENGTH
		car.state.heading = road.headings[i]
		car.state.v_fwd = 80.0
		car.input_frame.steer = side
		car.global_position = road.positions[i]
		check(car._inside_yaw_limit() == open, "keep the racing line free")
		car.global_position += road.right(i) * side * (road.rail(i, side) - car.spec.width * 0.5 - 0.45)
		var limit := car._inside_yaw_limit()
		if side > 0.0:
			check(is_finite(limit.x) and limit.x < 0.0 and limit.y == INF, "right guard leaves left recovery free")
		else:
			check(is_finite(limit.y) and limit.y > 0.0 and limit.x == -INF, "left guard leaves right recovery free")
		car.input_frame.steer = -side
		check(car._inside_yaw_limit() == open, "do not fight countersteer")
		car.input_frame.steer = side
		car.input_frame.drift = true
		check(car._inside_yaw_limit() == open, "do not override the handbrake")
		car.input_frame.drift = false
		car.state.drift_state = CarState.Drift.DRIFTING
		check(car._inside_yaw_limit() == open, "do not interrupt a slide")
		car.state.drift_state = CarState.Drift.GRIP
		car.state.v_fwd = 8.0
		check(car._inside_yaw_limit() == open, "shallow bend at low speed")
		car.state.v_fwd = 80.0
		car.spec.assist_strength = 0.13
		check(car._inside_yaw_limit() == open, "lower levels retain manual control")
	car.free()


func test_braking_replans_when_the_player_switches_drift_assist() -> void:
	var road := TrackPath.from_segments([["S", 200.0, 0.0], ["R", 35.0, 90.0, 0.0]])
	var plan := PathDriver.new(road)
	var spec := CarCatalog.make_spec(CarCatalog.get_def("gt"))
	var at := road.index_at(192.0)
	var speed := 25.0
	plan.configure_assist(spec, 5)
	var pedal := plan.assist_pedals(at, speed)
	plan.configure_assist(spec, 10)
	check(plan.assist_pedals(at, speed).brake == pedal.brake, "normal corner with automatic slides")
	spec.auto_drift = false
	plan.configure_assist(spec, 10)
	check(plan.assist_pedals(at, speed).brake > 0.9, "leave grip for the turn when slides are off")
	spec.auto_drift = true
	plan.configure_assist(spec, 5)
	check(plan.assist_pedals(at, speed).throttle == pedal.throttle, "old plan cleared")
	check(plan.assist_pedals(at, speed).brake == pedal.brake, "normal pedal restored")


func test_an_upcoming_hairpin_cannot_relax_the_limit_of_a_current_bend() -> void:
	var road := TrackPath.from_segments([["R", 28.0, 95.0, 0.0], ["L", 8.0, 180.0, 0.0]])
	var plan := PathDriver.new(road)
	var spec := CarCatalog.make_spec(CarCatalog.get_def("gt"))
	plan.configure_assist(spec, 5)
	var early := road.index_at(12.0)
	var entry := road.index_at(44.0)
	var speed := 23.0
	var first := plan.assist_pedals(early, speed)
	var last := plan.assist_pedals(entry, speed)
	plan.configure_assist(spec, 10)
	check(first.brake > 0.0 and plan.assist_pedals(early, speed).brake >= first.brake, "do not coast in the earlier turn")
	check(plan.assist_pedals(entry, 13.0).brake > 0.65, "save grip through the hairpin")
	check(plan.assist_pedals(entry, speed).brake >= last.brake, "approach the narrowest part under control")
