extends SceneTree
## G03, G08. Runs the real race scene and input adapter using an isolated
## player profile. Use the physical clearance of R31 with the assembled model.
const HZ := 60

func _initialize() -> void:
	var tmp := OS.get_environment("TMPDIR").simplify_path()
	if not tmp.is_absolute_path() or not "/agent-tmp/TougeRun/" in tmp or OS.get_environment("GUIA_TEST_PROFILE")!="isolated" or not OS.get_user_data_dir().begins_with(tmp+"/") or Engine.physics_ticks_per_second!=HZ:
		printerr("Expected 60 Hz physics and a fresh external test profile.")
		quit(2)
		return
	measure.call_deferred()


func measure() -> void:
	for test: String in OS.get_cmdline_user_args():
		var params := test.split(",")
		var result := await drive(params[0],params[1],params[2]=="rev",int(params[3]),int(params[4]),params[5])
		var samples: Array = result.samples
		result.erase("samples")
		print("DRIVE ",JSON.stringify(result))
		result.samples = samples
		var file := FileAccess.open("user://"+test.replace(",","-")+".json",FileAccess.WRITE)
		file.store_string(JSON.stringify(result)+"\n")
		file.close()
	quit()


func drive(id: String, track: String, rev: bool, steer: int, brake: int, weather: String) -> Dictionary:
	GameConfig.track_id = track
	GameConfig.reverse = rev
	GameConfig.time_of_day = "night" if weather == "rain" else "day"
	GameConfig.weather = "" if weather == "clear" else weather
	GameConfig.car_id = id
	GameConfig.set_mode_index(0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	var path: TrackPath = main.get("track_path")
	var lap_length := TrackCatalog.build_path(TrackCatalog.get_def(track)).length
	var car: ArcadeCar = main.get("car")
	var director: RaceDirector = main.get("director")
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	driver.max_speed = 100.
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main,"_on_frame"))
	ControlPrefs.steer_level = steer
	ControlPrefs.brake_level = brake
	main.call("_apply_controls",false)
	var result := {"id":id,"track":track,"reverse":rev,"steer":steer,"brake":brake,"weather":weather,
		"physics_id":car.spec.car_id,"peak_kw":car.spec.wheel_kw,"body":car.look.body,
		"packaged_shell":ResourceLoader.exists("res://game/assets/models/cars/"+id+".scn")}
	var max_step := 0
	var airborne := 0
	var air_frames := []
	var full_steer := 0.
	var left_lean := 0.0
	var right_lean := 0.0
	var rider_error := 0.0
	var peak_rpm := 0.0
	var body := car.visual_root.get_node("Body") as Node3D
	var wheelset := car.visual_root.get_node("Wheels") as Node3D
	result["wheel_count"] = wheelset.get_child_count()
	result["actual_shell"] = body.has_node("Shell") and body.has_node("ShadowProxy") and car.visual_root.has_meta("wheel_radius")
	if id == "gt":
		result["packaged_shell"] = ResourceLoader.exists(CarVisualBuilder.CONCEPT_LEAN) and ResourceLoader.exists(CarVisualBuilder.CONCEPT_BODY)
		result["actual_shell"] = body.has_node("Model/BodyMerged") and body.has_node("Model/ShadowProxy")
	result["shape"] = "front and rear sphere" if car.has_node("GroundWheelF") and car.has_node("GroundWheelR") else "pair of capsules"
	var peak := 0.
	var slow := INF
	var margin := INF
	var tight := 0.
	var pin_clearance := INF
	var height_prev := INF
	var peak_height := 0.0
	var peak_step := 0.0
	var heights := 0
	var peak_at := 0.0
	var pin_height := 0.0
	var pin_step := 0.0
	var lean := 0.
	var t100 := -1.
	var t200 := -1.
	var max_gear := 0
	var shift_count := 0
	var drifts := 0
	var last_hits := 0
	var contact := []
	var rows := []
	var prev_s := 0.
	var stuck_s := 0.
	for step in HZ * (940 if path.length>9700 else 470):
		if director.phase == RaceDirector.Phase.FINISHED:
			break
		if director.elapsed > 0.5 and not car.telemetry.on_ground:
			airborne += 1
			var state := car.get_world_3d().direct_space_state
			var link := PhysicsRayQueryParameters3D.create(car.global_position+Vector3.UP*.14,car.global_position-Vector3.UP*8.)
			link.exclude = [car.get_rid()]
			var found := state.intersect_ray(link)
			var height := -100.0
			if not found.is_empty():
				height = car.global_position.y - found.position.y
			air_frames.append([roundi(director.elapsed*1000),driver.progress(),car.telemetry.speed_kmh,car.global_position.y,car.velocity.y,height])
		full_steer = maxf(full_steer, absf(car.state.steer_angle))
		left_lean = maxf(left_lean,car.state.lean_angle)
		right_lean = minf(right_lean,car.state.lean_angle)
		peak_rpm = maxf(peak_rpm,car.state.rpm)
		if car.spec.two_wheeler:
			rider_error = maxf(rider_error, maxf(absf(body.rotation.z-car.state.lean_angle), absf(wheelset.rotation.z-car.state.lean_angle)))
		var prev := driver.index
		var command := driver.drive(car)
		main.call("_on_frame",command)
		max_step = maxi(max_step, absi(driver.index-prev))
		var s := driver.progress()
		var kmh := car.telemetry.speed_kmh
		if kmh>=100. and t100<0:
			t100 = director.elapsed
		if kmh>=200. and t200<0:
			t200 = director.elapsed
		peak = maxf(kmh,peak)
		lean = maxf(lean,absf(car.state.lean_angle))
		if car.state.drift_state != CarState.Drift.GRIP:
			drifts += 1
		if car.state.gear>max_gear:
			shift_count += 1
			max_gear = car.state.gear
		var lateral := (car.global_position-path.positions[driver.index]).dot(path.right(driver.index))
		var left := path.rail(driver.index,lateral)-absf(lateral)-car.spec.width*.5
		if left<margin:
			margin = left
			tight = s
		var odometer := lap_length-s if rev else s
		var pin := track=="TRK-15" and odometer>4500. and odometer<4630.
		if director.elapsed > 0.5:
			var query := PhysicsRayQueryParameters3D.create(car.global_position+Vector3.UP*.3,car.global_position-Vector3.UP*4.,car.collision_mask,[car.get_rid()])
			var point := car.get_world_3d().direct_space_state.intersect_ray(query)
			if not point.is_empty():
				var height := car.global_position.y - float(point.position.y)
				heights += 1
				if height > peak_height:
					peak_height = height
					peak_at = odometer
				if height_prev != INF:
					peak_step = maxf(peak_step, absf(height - height_prev))
					if pin:
						pin_step = maxf(pin_step, absf(height - height_prev))
				height_prev = height
				if pin:
					pin_height = maxf(pin_height,height)
		if pin:
			slow=minf(slow,kmh)
			pin_clearance = minf(pin_clearance,body_margin(car,path,driver.index))
		if car.telemetry.wall_hits>last_hits:
			contact.append([roundi(s),roundi(kmh),snappedf(lateral,.01)])
			last_hits = car.telemetry.wall_hits
		if step % 3 == 0 and ((s>250. and s<1830.) or (odometer>4480. and odometer<4650.)):
			rows.append([roundi(director.elapsed*1000.),roundi(s),snappedf(kmh,.01),snappedf(car.input_frame.throttle,.01),
				snappedf(car.input_frame.brake,.01),snappedf(lateral,.01),car.state.gear,roundi(car.state.rpm),snappedf(car.state.lean_angle,.001)])
		if s>prev_s:
			prev_s=s
			stuck_s=0.
		elif director.elapsed>1.:
			stuck_s+=1./HZ
			if stuck_s>6.:break
		await physics_frame
		await process_frame
	result.merge({"road_samples":heights,"peak_height_m":peak_height,"peak_step_m":peak_step,"peak_at":peak_at,
		"pin_height_m":pin_height,"pin_step_m":pin_step,"air_frames":air_frames,"airborne_ticks":airborne,"left_lean":left_lean,"right_lean":right_lean,"max_steer":full_steer,
		"max_rider_error":rider_error,"peak_rpm":peak_rpm,"max_kmh":peak,"t100":t100,"t200":t200,"ms":director.final_ms(),"splits":Array(director.splits_ms),
		"hits":car.telemetry.wall_hits,"resets":director.resets,"max_step":max_step,"valid":director.valid,
		"finish":director.phase==RaceDirector.Phase.FINISHED,"max_gear":max_gear,"gears_visited":shift_count,
		"drift_frames":drifts,"min_margin":margin,"tightest_at":tight,"contacts":contact,
		"lean_deg":rad_to_deg(lean),"min_pin_kmh":slow if slow!=INF else null,"pin_clearance":pin_clearance if pin_clearance!=INF else null,"progress":prev_s,"samples":rows})
	main.queue_free()
	await process_frame
	return result


## Road-plane proxy only. Compare all four box corners and both side midpoints
## against the nearest lane cross section. Real wall contacts come from ArcadeCar.
func body_margin(car: ArcadeCar, path: TrackPath, index: int) -> float:
	var left := INF
	for x: float in [-.5,.5]:
		for z: float in [-.5,0.,.5]:
			var p := car.global_transform * Vector3(x*car.spec.width,0.,z*car.spec.length)
			var i := path.nearest_index(p,index,4,4)
			var offset := (p-path.positions[i]).dot(path.right(i))
			left=minf(left,path.rail(i,offset)-absf(offset))
	return left
