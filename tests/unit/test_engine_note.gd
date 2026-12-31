extends TestCase


func test_engine_resources_are_bound_to_their_own_cars() -> void:
	var heard := {}
	for id: String in ["muscle", "hyper", "sedan", "pod", "liner", "coupe",
			"sprint", "roadster", "apex", "vector", "kart", "formula", "grandprix", "moto"]:
		var path := "res://game/assets/audio/motors/" + id + ".res"
		check(ResourceLoader.exists(path), id + " has a separate combustion loop")
		if not ResourceLoader.exists(path):
			continue
		var loop := load(path) as AudioStreamWAV
		check(loop != null and not loop.stereo and loop.mix_rate == 24000, id + " mono PCM at 24 kHz")
		check(loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.loop_begin == 0, id + " starts at zero")
		check(loop.data.size() == 2 * loop.loop_end and loop.loop_end == 38400, id + " has 40 full cycles")
		check(FileAccess.get_file_as_bytes(path).size() <= 96 * 1024, id + " local download cost")
		var pcm := loop.data
		var sum := 0
		var peak := 0
		for offset in range(0, pcm.size(), 2):
			var v := pcm.decode_s16(offset)
			peak = maxi(peak, absi(v))
			sum += v
		check(peak < 30000 and peak > 8000 and absi(sum) < loop.loop_end, id + " level and DC")
		check(absi(pcm.decode_s16(0) - pcm.decode_s16(pcm.size() - 2)) < 5899, id + " seam")
		var key := hash(pcm)
		check(not heard.has(key), id + " distinct pressure trace")
		heard[key] = 1


func test_original_drivetrains_and_unknown_ids_retain_their_fallback() -> void:
	for id: String in ["gt", "tofu", "proto_a", "", "../../unknown"]:
		check(CarFx.motor_loop(id) == null, id + " uses original recordings")
	for id: String in CarFx.MOTOR_CARS:
		var a := CarFx.motor_loop(id)
		check(a != null and a.resource_path.ends_with("/" + id + ".res"), id + " loads its own loop")
	var last := Vector3.ZERO
	for rpm in range(900, 8250, 50):
		var open := CarFx.engine_mix(float(rpm), 1.0, true)
		var off := CarFx.engine_mix(float(rpm), 0.0, true)
		check(open.z > off.z and open.z <= 0.4 and off.z > 0, "pressure changes with load")
		check(open.x >= 0 and open.y >= 0 and open.x + open.y + open.z < 0.61, "gain stays bounded")
		if rpm > 900:
			check(last.distance_to(open) < 0.04, "smooth changes across " + str(rpm))
		last = open


## The physics state and audio run together here, without loading any meshes.
func _audio_car(def: Dictionary) -> ArcadeCar:
	var car := ArcadeCar.new()
	car.spec = CarCatalog.make_spec(def)
	var visual := Node3D.new()
	visual.name = "Visual"
	car.add_child(visual)
	for label in ["Body", "Wheels"]:
		var part := Node3D.new()
		part.name = label
		visual.add_child(part)
	(Engine.get_main_loop() as SceneTree).root.add_child(car)
	car.set_physics_process(false)
	var fx := CarFx.new()
	fx.name = "Sound"
	car.add_child(fx)
	fx.set_process(false)
	car.telemetry.on_ground = true
	return car


func _listen(car: ArcadeCar, frames: int) -> void:
	var fx := car.get_node("Sound") as CarFx
	for i in frames:
		car.telemetry.forward_speed_mps = car.state.v_fwd
		car.telemetry.speed_kmh = absf(car.state.v_fwd) * 3.6
		fx._process(1.0 / 60.0)


func test_competition_audio_uses_physics_and_each_redline() -> void:
	for def in CarCatalog.expansion():
		var car := _audio_car(def)
		var fx := car.get_node("Sound") as CarFx
		var spec := car.spec
		var id := spec.car_id
		check(fx.debug_state().engine_note == id, id + " plays its own motor")
		_listen(car, 60)
		near(fx.rpm(), spec.idle_rpm, 1.0, id + " cold start")
		fx.rev_throttle = 1.0
		_listen(car, 60)
		near(fx.rpm(), spec.redline_rpm * 0.85, 1.0, id + " pre-start free rev")
		fx.launch()
		car.input_frame.throttle = 1.0
		car.state.v_fwd = spec.transmission[0] * 0.965
		CarDynamics.step(car.state, spec, car.input_frame, 1.0 / 60.0)
		_listen(car, 60)
		near(fx.rpm(), car.state.rpm, 1.0, id + " follows crank above 9000 rpm too")
		near(fx._engine.pitch_scale, car.state.rpm / CarFx.MOTOR_RPM, 0.001, id + " full pitch range")
		check(fx._gear == 1 and fx._shift_hold == 0.0, id + " no speed-table shifts")
		var open := fx._engine.volume_db
		car.input_frame.throttle = 0.0
		_listen(car, 60)
		check(fx._engine.volume_db < open - 5.0, id + " exhaust closes on lift")
		near(fx.rpm(), car.state.rpm, 1.0, id + " load cannot change the gear ratio")
		car.free()


func test_only_forward_loaded_shifts_cut_the_engine() -> void:
	for def in CarCatalog.expansion():
		var car := _audio_car(def)
		var fx := car.get_node("Sound") as CarFx
		var spec := car.spec
		var id := spec.car_id
		car.input_frame.throttle = 1.0
		_listen(car, 1)
		for index in spec.transmission.size() - 1:
			car.state.v_fwd = spec.transmission[index] * 0.99
			CarDynamics.step(car.state, spec, car.input_frame, 1.0 / 60.0)
			_listen(car, 1)
			check(fx._gear == index + 2 and fx._shift_hold > 0.0, id + " upshift " + str(index + 2))
			for i in 12:
				CarDynamics.step(car.state, spec, car.input_frame, 1.0 / 60.0)
				_listen(car, 1)
			check(fx._shift_hold == 0.0, id + " cut ends with the transmission")
		car.input_frame.throttle = 0.0
		car.state.v_fwd = spec.transmission[0] * 0.75
		CarDynamics.step(car.state, spec, car.input_frame, 1.0 / 60.0)
		_listen(car, 1)
		check(fx._gear == 1 and fx._shift_hold == 0.0, id + " no upshift on deceleration")
		car.reset_to_spawn()
		_listen(car, 1)
		check(fx._pops_left == 0 and fx._shift_hold == 0.0, id + " recovery cancels transients")
		near(fx.rpm(), spec.idle_rpm, 1.0, id + " recovery returns to idle")
		car.state.v_fwd = -spec.reverse_max_speed
		car.input_frame.brake = 1.0
		CarDynamics.step(car.state, spec, car.input_frame, 1.0 / 60.0)
		_listen(car, 60)
		check(fx._gear == -1 and fx._shift_hold == 0.0, id + " reverse has no upshift")
		near(fx.rpm(), car.state.rpm, 1.0, id + " reverse rpm")
		car.free()


func test_unloaded_airborne_and_skipped_shifts_are_quiet() -> void:
	var car := _audio_car(CarCatalog.get_def("grandprix"))
	var fx := car.get_node("Sound") as CarFx
	for scenario: String in ["lift", "air", "skip", "flag"]:
		car.reset_to_spawn()
		car.state.v_fwd = car.spec.transmission[1 if scenario == "skip" else 0] * 0.99
		car.input_frame.throttle = 0.0 if scenario == "lift" else 1.0
		car.telemetry.on_ground = scenario != "air"
		fx.after_flag = scenario == "flag"
		CarDynamics.step(car.state, car.spec, car.input_frame, 1.0 / 60.0)
		_listen(car, 1)
		check(car.state.gear > 1 and fx._shift_hold == 0.0, scenario + " causes no artificial upshift")
	car.free()


func test_local_opponent_follows_the_same_crank_with_one_voice() -> void:
	for def in CarCatalog.expansion():
		var car := _audio_car(def)
		# The local rival has a simulation. Remote cars only receive poses.
		car.set_physics_process(true)
		var sound := RivalSound.new()
		sound.rival = car
		sound.listener = car
		car.add_child(sound)
		car.set_physics_process(false)
		sound.set_process(false)
		check(sound.get_child_count() == 1, "one spatial player per opponent")
		check(sound._engine.stream == CarFx.motor_loop(car.spec.car_id), car.spec.car_id + " exhaust on opponent")
		car.state.v_fwd = car.spec.transmission[0] * 0.94
		car.input_frame.throttle = 1.0
		CarDynamics.step(car.state, car.spec, car.input_frame, 1.0 / 60.0)
		for i in 60:
			sound._process(1.0 / 60.0)
		near(sound._engine.pitch_scale, car.state.rpm / CarFx.MOTOR_RPM, 0.001, car.spec.car_id + " rival rpm")
		car.free()
