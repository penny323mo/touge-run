extends SceneTree
## Fixed 60 Hz: frame-to-frame distance from chassis origin to actual road.
## Same driver, assists and ray on the published baseline and candidate.

func _initialize() -> void:
	if OS.get_environment("GUIA_TEST_PROFILE")!="isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME")+"/") or Engine.physics_ticks_per_second!=60:
		quit(2)
		return
	measure.call_deferred()


func band() -> Dictionary:
	return {"samples":0,"air":0,"hits":0,"crest_m":0.,"max_gap_m":0.,"max_step_m":0.,"step_m":0.,"near_4023":0.,"sharp":0}


func measure() -> void:
	for rev in [false,true]:
		for id: String in ["gt","tofu"]:
			GameConfig.track_id="TRK-15"
			GameConfig.car_id=id
			GameConfig.reverse=rev
			GameConfig.time_of_day="day"
			GameConfig.weather="clear"
			GameConfig.set_mode_index(0)
			var main: Node3D=load("res://game/scenes/boot/main.tscn").instantiate()
			root.add_child(main)
			await physics_frame
			var path: TrackPath=main.get("track_path")
			var car: ArcadeCar=main.get("car")
			var length: float=main.get("lap_length")
			var director: RaceDirector=main.get("director")
			var driver:=PathDriver.new(path)
			driver.index=path.nearest_index(car.global_position)
			(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main,"_on_frame"))
			ControlPrefs.steer_level=5
			ControlPrefs.brake_level=5
			main.call("_apply_controls",false)
			var ray:=PhysicsRayQueryParameters3D.new()
			ray.exclude=[car.get_rid()]
			ray.collision_mask=car.collision_mask
			var space:=car.get_world_3d().direct_space_state
			var last:=INF
			var sectors:={"pin":band(),"other":band()}
			for tick in range(60*320):
				if director.phase==RaceDirector.Phase.FINISHED: break
				if director.elapsed>.5:
					var s:=driver.progress()
					var at:=length-s if rev else s
					var row: Dictionary=sectors.pin if at>4500. and at<4630. else sectors.other
					ray.from=car.global_position+Vector3.UP*.45
					ray.to=car.global_position-Vector3.UP*4.
					var found:=space.intersect_ray(ray)
					row.samples+=1
					row.air+=int(not car.telemetry.on_ground)
					row.sharp+=int(car.is_on_floor() and car.global_basis.y.dot(car.get_floor_normal())<cos(deg_to_rad(1.5)))
					if not found.is_empty():
						row.hits+=1
						var gap:=car.global_position.y-float(found.position.y)
						if gap>row.max_gap_m:
							row.max_gap_m=gap
							row.crest_m=at
						if last!=INF and absf(gap-last)>row.max_step_m:
							row.max_step_m=absf(gap-last)
							row.step_m=at
						if absf(at-4023.)<16.: row.near_4023=maxf(row.near_4023,gap)
						last=gap
				main.call("_on_frame",driver.drive(car))
				await physics_frame
				await process_frame
			var result:={"id":id,"rev":rev,"ms":director.final_ms(),"splits":director.splits_ms,"sectors":sectors,
				"valid":director.valid,"hits":car.telemetry.wall_hits,"resets":director.resets,
				"finish":director.phase==RaceDirector.Phase.FINISHED}
			print("ROAD ",JSON.stringify(result))
			if not result.finish or not result.valid or result.hits or result.resets:
				quit(3)
				return
			main.queue_free()
			await process_frame
	quit()
