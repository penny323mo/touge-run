extends SceneTree
## Real race scene at 60 Hz. Command the normal car input stream with
## PathDriver, raising its desired speed to 100 m/s for every car. No
## substitutions, teleporting, speed overrides on the car, or section starts.
## The optional seventh argument flat uses the game's novice full-gas driver.
## This driver steers, but never requests the brakes itself.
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
		var result := await drive(params[0],params[1],params[2]=="rev",int(params[3]),int(params[4]),params[5],params.size()==7 and params[6]=="flat")
		var samples: Array = result.samples
		result.erase("samples")
		print("DRIVE ",JSON.stringify(result))
		result.samples = samples
		var file := FileAccess.open("user://"+test.replace(",","-")+".json",FileAccess.WRITE)
		file.store_string(JSON.stringify(result)+"\n")
		file.close()
	quit()


func drive(id: String, track: String, rev: bool, steer: int, brake: int, weather: String, flat: bool) -> Dictionary:
	GameConfig.track_id = track
	GameConfig.reverse = rev
	GameConfig.time_of_day = "dusk"
	GameConfig.weather = weather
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
	ControlPrefs.drift_assist = false
	ControlPrefs.steer_level = steer
	ControlPrefs.brake_level = brake
	main.call("_apply_controls",false)
	var result := {"drift_assist":ControlPrefs.drift_assist,"input":"flat" if flat else "paced","id":id,"time":GameConfig.time_of_day,"track":track,"reverse":rev,"steer":steer,"brake":brake,"weather":weather,
		"physics_id":car.spec.car_id,"peak_kw":car.spec.wheel_kw,"body":car.look.body,
		"packaged_shell":ResourceLoader.exists("res://game/assets/models/cars/"+id+".scn")}
	var max_step := 0
	var peak := 0.
	var slow := INF
	var margin := INF
	var tight := 0.
	var pin_clearance := INF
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
		var prev := driver.index
		var command := driver.drive_flat_out(car) if flat else driver.drive(car)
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
		if track=="TRK-15" and odometer>4500. and odometer<4630.:
			slow=minf(slow,kmh)
			pin_clearance = minf(pin_clearance,body_margin(car,path,driver.index))
		if car.telemetry.wall_hits>last_hits:
			contact.append([roundi(s),roundi(kmh),snappedf(lateral,.01)])
			last_hits = car.telemetry.wall_hits
		if step % 6 == 0:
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
	result.merge({"max_kmh":peak,"t100":t100,"t200":t200,"ms":director.final_ms(),"splits":Array(director.splits_ms),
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
