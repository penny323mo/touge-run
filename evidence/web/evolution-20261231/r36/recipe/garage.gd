extends SceneTree
## Move the real showroom orbit to fixed, reachable poses. Save the 3D viewport
## and an unmodified full frame together so tiny details can be judged in context.

func _initialize() -> void:
	var dir := OS.get_environment("CONCEPT_STILLS")
	var home := OS.get_environment("HOME")
	if home.is_empty() or not OS.get_user_data_dir().begins_with(home + "/") or not DirAccess.dir_exists_absolute(dir):
		quit(2)
		return
	run.call_deferred(dir)


func run(dir: String) -> void:
	SaveService.set_option("music", false)
	GameConfig.query_applied = true
	GameConfig.car_id = "gt"
	GameConfig.set_mode_index(0)
	GameConfig.menu_page = 0
	ControlPrefs.load_saved(true)
	var menu: Control = load("res://game/scenes/menus/menu.tscn").instantiate()
	root.add_child(menu)
	menu.set_process(false)
	for i in 5:
		await process_frame
	menu.call("set_page", preload("res://game/scripts/ui/menu.gd").Page.CAR)
	await process_frame
	menu.call("_set_enlarged", true)
	var orbit: GarageOrbit = menu.get("_orbit")
	var bay: GarageStudio = menu.get("_bay")
	var turntable: Node3D = menu.get("_turntable")
	var lens: Camera3D = menu.get("_cam")
	var vp: SubViewport = menu.get("_vp")
	var report := {}
	for color: int in [0,2,3]:
		menu.call("_pick_paint", color)
		for i in 5:
			await process_frame
		var angles := [0,35,70,90,117,142,180,218,254,298,325] if color == 0 else [0,35,142,180]
		for side: String in ["bay","street"]:
			var active := side == "bay"
			if bay.visible != active:
				var room: Button = menu.get("_bay_button")
				room.pressed.emit()
			for angle: int in angles:
				if angle != 0 and angle != 35 and angle != 142 and angle != 180 and not active:
					continue
				orbit.manual = true
				orbit.preset = -1
				orbit.angle = wrapf(deg_to_rad(angle), -PI, PI)
				orbit.elevation = 0.108
				menu.set("_swing", 0.0)
				menu.call("_process", 0.0)
				for i in 5:
					await process_frame
				await RenderingServer.frame_post_draw
				if not orbit.enlarged or bay.visible != active or GameConfig.car_id != "gt" or CarCatalog.paint_index("gt") != color:
					push_error("Unexpected car or view")
					quit(1)
					return
				var key := "%s-%d-%03d" % [side,color,angle]
				var scene := vp.get_texture().get_image()
				var path := dir.path_join(key + ".png")
				if scene.save_png(path) != OK:
					quit(1)
					return
				var row := {"mesh": str(turntable.global_transform),"camera":str(lens.global_transform),
					"fov":lens.fov,"paint":color,"angle":orbit.angle,"elevation":orbit.elevation,
					"size":str(scene.get_size()),"msaa":vp.msaa_3d,"scale":vp.scaling_3d_scale,"sha":FileAccess.get_sha256(path)}
				if color == 0 and (angle in [0,35,90,142,180]):
					var full := dir.path_join("full-" + key + ".png")
					if root.get_texture().get_image().save_png(full) != OK:
						quit(1)
						return
					row["full"] = FileAccess.get_sha256(full)
				report[key] = row
			if not bay.visible:
				var room: Button = menu.get("_bay_button")
				room.pressed.emit()
	var f := FileAccess.open(dir.path_join("views.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"\t")+"\n")
	f.close()
	print("GT views ",report.size())
	menu.queue_free()
	await process_frame
	quit(0)
