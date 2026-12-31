extends SceneTree
## Controlled flat approach. These are advisory and pedal measurements.
## Positions stop at turn-in. Full lap receipts are produced by drive.gd.
const HZ := 60.0
const STRAIGHT := 460.0


func _initialize() -> void:
	var home := OS.get_environment("HOME")
	if OS.get_environment("GARAGE_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(home + "/"):
		quit(2)
		return
	var evidence := []
	for radius in [35.0, 120.0, 250.0]:
		var road := TrackPath.from_segments([["S", STRAIGHT, 0.0], ["R", radius, 90.0, 0.0]])
		for surface in [1.0, 0.86]:
			for def in CarCatalog.all():
				var spec := CarCatalog.make_spec(def, surface)
				for level in [0, 5, 10]:
					evidence.append(approach(spec, road, radius, surface, level))
	var file := FileAccess.open("user://approach.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(evidence) + "\n")
	file.close()
	print("APPROACH ", evidence.size())
	quit()


func approach(spec: CarSpec, path: TrackPath, radius: float, surface: float, level: int) -> Dictionary:
	var plan := PathDriver.new(path)
	plan.configure_assist(spec, level)
	var state := CarState.new()
	state.v_fwd = minf(240.0 / 3.6, spec.max_speed * 0.97)
	var target := plan.corner_speed(1.0 / radius)
	var row := {"id": spec.car_id, "radius_m": radius, "surface": surface, "level": level,
		"initial_kmh": state.v_fwd * 3.6, "target_kmh": target * 3.6,
		"lat_use": target * target / (radius * spec.lateral_limit(target))}
	var metres := 0.0
	for i in 2400:
		var at := path.index_at(metres)
		var speed := state.v_fwd
		var cue := plan.corner_cue(at, speed, path.length)
		var pressure := RacingLine.pressure(plan, at, speed, cue)
		var command := VehicleInputFrame.make(0.0, 1.0, 0.0)
		var pedal := ControlPrefs.with_auto_brake(command, plan.assist_pedals(at, speed), level)
		if not cue.is_empty() and not row.has("cue_m"):
			row.cue_m = STRAIGHT - metres
			row.board_kmh = cue.target
		if pressure >= 0.5 and not row.has("amber_m"):
			row.amber_m = STRAIGHT - metres
		if pressure >= 0.99 and not row.has("red_m"):
			row.red_m = STRAIGHT - metres
		if pedal.brake > 0.05 and not row.has("brake_m"):
			row.brake_m = STRAIGHT - metres
		CarDynamics.step(state, spec, pedal, 1.0 / HZ)
		metres += state.v_fwd / HZ
		if metres >= STRAIGHT:
			row.entry_kmh = state.v_fwd * 3.6
			row.entry_use = state.v_fwd * state.v_fwd / (radius * spec.lateral_limit(state.v_fwd))
			break
	return row
