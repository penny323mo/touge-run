extends SceneTree
## Full fixed-clock drives. Sample actual contact surfaces at the underside of
## both meshes. This is sampled road clearance, not a continuous collision test.
const HZ := 60
const STRIDE := 6
const CELL := 0.18


func _initialize() -> void:
	var home := OS.get_environment("HOME")
	if home.is_empty() or OS.get_environment("GARAGE_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(home + "/") or Engine.physics_ticks_per_second != HZ:
		quit(2)
		return
	drive.call_deferred()


# Lowest actual vertex per square in vehicle coordinates. The vertex remains
# in its mesh frame, so the suspension and roll still move it during a drive.
func sole(body: Node3D, part: MeshInstance3D) -> PackedVector3Array:
	var cells := {}
	var relative := body.global_transform.affine_inverse() * part.global_transform
	for surface in part.mesh.get_surface_count():
		var points: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for p in points:
			var v := relative * p
			if v.y > 0.29:
				continue
			var cell := Vector2i(floori(v.x / CELL), floori(v.z / CELL))
			if not cells.has(cell) or v.y < (relative * (cells[cell] as Vector3)).y:
				cells[cell] = p
	return PackedVector3Array(cells.values())


func drive() -> void:
	var args := OS.get_cmdline_user_args()
	SaveService.set_option("music", false)
	GameConfig.track_id = args[0]
	GameConfig.car_id = "gt"
	GameConfig.reverse = args[1] == "rev"
	GameConfig.time_of_day = "day"
	GameConfig.weather = ""
	GameConfig.set_mode_index(0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	while paused:
		await process_frame
	var road: TrackPath = main.get("track_path")
	var car: ArcadeCar = main.get("car")
	var director: RaceDirector = main.get("director")
	var driver := PathDriver.new(road)
	driver.index = road.nearest_index(car.global_position)
	driver.max_speed = 100.
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main,"_on_frame"))
	ControlPrefs.steer_level = 5
	ControlPrefs.brake_level = 5
	main.call("_apply_controls", false)
	var parts: Array[MeshInstance3D] = []
	var samples := []
	var checks := [0, 0]
	var below := [0, 0]
	var misses := [0, 0]
	for name: String in ["BodyMerged", "RearTrim"]:
		var part := car.visual_root.find_child(name, true, false) as MeshInstance3D
		if part == null:
			push_error("No " + name)
			quit(2)
			return
		parts.append(part)
		samples.append(sole(car.visual_root.get_node("Body"), part))
	var space := car.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = car.collision_mask
	query.exclude = [car.get_rid()]
	var rows := []
	var lows := [INF, INF]
	var worst := [{}, {}]
	var peak := 0.
	for tick in HZ * 880:
		if director.phase == RaceDirector.Phase.FINISHED:
			break
		main.call("_on_frame",driver.drive(car))
		await physics_frame
		await process_frame
		peak = maxf(peak,car.telemetry.speed_kmh)
		if tick % STRIDE or director.phase != RaceDirector.Phase.RUNNING:
			continue
		var row := [tick, driver.progress(), roundi(director.elapsed * 1000),
			snappedf(car.telemetry.speed_kmh, .01), car.brake_lights_on(), str(car.global_transform)]
		for i in parts.size():
			var minimum := INF
			var pose := parts[i].global_transform
			for vertex: Vector3 in samples[i]:
				var p := pose * vertex
				query.from = p + Vector3.UP * .5
				query.to = p - Vector3.UP
				var hit := space.intersect_ray(query)
				if hit.is_empty() or (hit.normal as Vector3).y < cos(car.floor_max_angle):
					misses[i] += 1
					continue
				checks[i] += 1
				var d := (p - (hit.position as Vector3)).dot(hit.normal) * 1000.
				if d < 0.:
					below[i] += 1
				minimum = minf(minimum, d)
				if d < lows[i]:
					lows[i] = d
					worst[i] = {"tick":tick, "road_m":driver.progress(), "point":str(p),
						"ground":str(hit.position),"normal":str(hit.normal),"brake":car.brake_lights_on()}
			row.append(snappedf(minimum, .01) if minimum != INF else null)
		rows.append(row)
	var info := {"track":GameConfig.track_id,"reverse":GameConfig.reverse,"pilot":"paced","assistance":[5,5],
		"clock":HZ,"stride":STRIDE,"cell_m":CELL,"sizes":[samples[0].size(),samples[1].size()],
		"travel":car.get("_body_travel"),"parts":["BodyMerged","RearTrim"],"checks":checks,"misses":misses,
		"below":below,"minimum_mm":lows,"worst":worst,"hits":car.telemetry.wall_hits,"peak_kmh":peak,
		"resets":director.resets,"ms":director.final_ms(),"valid":director.valid,"splits":Array(director.splits_ms),
		"finished":director.phase == RaceDirector.Phase.FINISHED,"samples":rows.size(),
		"fields":["tick","road_m","time_ms","kmh","braking","transform","body_mm","trim_mm"]}
	print("SUPPORT ", JSON.stringify(info))
	info["rows"] = rows
	var file := FileAccess.open(OS.get_environment("GT_PROOF"), FileAccess.WRITE)
	file.store_line(JSON.stringify(info))
	file.close()
	main.queue_free()
	await process_frame
	var ok: bool = info.finished and info.valid and not info.hits and not info.resets
	quit(0 if ok else 1)
