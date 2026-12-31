extends "res://tests/integration/check_guia_runoff.gd"
## Collision against the real race scene. Only the initial pose/speed is
## injected. The same GT body, floor shapes and wall response run on all laps.

func _initialize() -> void:
	if OS.get_environment("HK_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME")+"/"):
		quit(2)
		return
	_exercise.call_deferred()


func _open(rev: bool) -> void:
	GameConfig.track_id = "TRK-17"
	GameConfig.reverse = rev
	GameConfig.car_id = "gt"
	GameConfig.time_of_day = "day"
	GameConfig.set_mode_index(0)
	scene = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	while paused:
		await process_frame
	path = scene.get("track_path")
	car = scene.get("car")
	director = scene.get("director")
	(scene.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(scene,"_on_frame"))
	ControlPrefs.brake_level = 0
	car.spec.assist_strength = 0.
	car.spec.drift_corner_brake = 0.
	await physics_frame


func _probe(rev: bool) -> void:
	var ink := scene.get_node("Track").get_meta("twisk") as Image
	var space := car.get_world_3d().direct_space_state
	var casts := 0
	var missed := 0
	var invisible := 0
	var worst := 0.
	for m: int in [6511, 4048] + range(33, 11350, 37):
		var i := path.index_at(path.length-m if rev else float(m))
		for side: float in [-1.,1.]:
			var s := path.length-path.distance_at(i) if rev else path.distance_at(i)
			var metre := floori(s)
			var code := ink.get_pixel(metre%1024,metre/1024).g8
			var beam := (code&3 if ((side<0.) != rev) else (code>>2)&3)==1
			var dir := path.right(i)*side
			var edge := path.positions[i]+dir*path.rail(i)
			for height: float in [.37, 1.]:
				var start := edge+Vector3.UP*height-dir*.69
				var q := PhysicsRayQueryParameters3D.create(start,start+dir*1.42,1,[car.get_rid()])
				var result := space.intersect_ray(q)
				casts += 1
				if height>0.9:
					if not result.is_empty(): invisible += 1
				elif result.is_empty():
					missed += 1
				else:
					var offset := (Vector3(result.position)-edge).dot(dir)
					worst = maxf(worst,absf(offset-(-.055 if beam else .22)))
	print("TWISK PROFILE reverse ",rev," casts ",casts," missing ",missed," overhead ",invisible," worst m ",worst)
	_check(missed==0 and invisible==0 and worst<.018,"visible edge follows traffic hardware")


func _attempt(rev: bool, m: int, side: float, strike: bool) -> void:
	var i := path.index_at(path.length-m if rev else float(m))
	var out := path.right(i)*side
	var x := 1.65 if strike else path.rail(i)-car.spec.width*.5+.075
	var angle := -.43*side if strike else 0.
	var speed := 73. if strike else 42.
	await _place(path.positions[i]+out*x+Vector3.UP*.029,path.headings[i]+angle,speed)
	var hits := car.telemetry.wall_hits
	var resets := director.resets
	var overlap := 0.
	var low := INF
	var high := -INF
	var air := 0
	var samples := 36 if strike else 25
	for j in samples:
		scene.call("_on_frame",VehicleInputFrame.new())
		await physics_frame
		i = path.nearest_index(car.global_position,i)
		var body := (car.global_position-path.positions[i]).dot(path.right(i))*side+car.spec.width*.5-path.rail(i)
		if body>0.: overlap += car.state.speed()/60.
		low = minf(low,car.state.speed()*3.6)
		high = maxf(high,body)
		if not car.is_on_floor(): air += 1
	var got := car.telemetry.wall_hits-hits
	print("TWISK DRIVE reverse ",rev," at ",m," side ",side," strike ",strike," hits ",got,
		" beyond old m ",overlap," furthest ",high," low kph ",low," air ",air," resets ",director.resets-resets)
	_check(air<=1 and director.resets==resets and high<.28,"GT contained")
	if strike:
		_check(got==1,"first strike at the visible edge")
	else:
		_check(got==0 and overlap>3.6 and low>39.,"GT clear of former rail")


func _exercise() -> void:
	for rev: bool in [false,true]:
		await _open(rev)
		_probe(rev)
		for side: float in [-1.,1.]:
			await _attempt(rev,6488,side,false)
			await _attempt(rev,6488,side,true)
			await _attempt(rev,4048,side,true)
		await _close()
	print("TWISK edge errors ",errors)
	quit(1 if errors else 0)
