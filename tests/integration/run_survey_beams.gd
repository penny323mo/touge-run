extends SceneTree
## Real dusk or night race. Isolate the dipped material response from the road lights.

var failures := 0
var out := OS.get_environment("HK_PHOTO")
var direction := "rev" if OS.get_cmdline_user_args().has("rev") else "fwd"
var dusk := OS.get_cmdline_user_args().has("dusk")


func _initialize() -> void:
	if OS.get_environment("HK_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME")+"/"):
		quit(2)
		return
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	run.call_deferred()


func check(ok: bool, msg: String) -> void:
	if not ok:
		printerr("BEAM FAIL ", direction, " ", msg)
		failures += 1


func verify(mat: ShaderMaterial, lamp: SpotLight3D, prefix: String) -> void:
	var lens = mat.get_shader_parameter(prefix+"lens")
	if not lens is Vector4:
		check(false, prefix+"missing lens")
		return
	var t := lamp.global_transform
	var aim := -t.basis.z.normalized()
	var axis := Vector4(aim.x, aim.y, aim.z, cos(deg_to_rad(lamp.spot_angle)))
	var power := lamp.light_energy if lamp.is_visible_in_tree() else 0.0
	check(Vector3(lens.x, lens.y, lens.z).is_equal_approx(t.origin), prefix+"position")
	check(is_equal_approx(lens.w, power), prefix+"power")
	check(axis.is_equal_approx(mat.get_shader_parameter(prefix+"axis")), prefix+"axis")
	check(t.basis.y.normalized().is_equal_approx(mat.get_shader_parameter(prefix+"up")), prefix+"up")
	check(is_equal_approx(lamp.spot_range, mat.get_shader_parameter(prefix+"reach")), prefix+"range")


func readback(mat: ShaderMaterial, a: SpotLight3D, b: SpotLight3D, state: String) -> void:
	for k in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	verify(mat, a, "beam_")
	verify(mat, b, "rival_beam_")
	if not out.is_empty():
		var file := out.path_join(direction+"-"+state+".png")
		check(root.get_texture().get_image().save_png(file) == OK, "image")
	print("BEAMS ", state, " ", mat.get_shader_parameter("beam_lens"), " ", mat.get_shader_parameter("rival_beam_lens"))


func run() -> void:
	GameConfig.track_id = "TRK-16"
	GameConfig.car_id = "gt"
	GameConfig.reverse = direction == "rev"
	GameConfig.weather = "clear"
	GameConfig.time_of_day = "dusk" if dusk else "night"
	GameConfig.set_mode_index(0)
	GameConfig.versus = 2
	GameConfig.query_applied = true
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	while paused:
		await process_frame
	var car: ArcadeCar = main.get("car")
	var rival: ArcadeCar = main.get("rival")
	var camera: ChaseCamera = main.get("camera")
	var path: TrackPath = main.get("track_path")
	var mat: ShaderMaterial = main.get_node("Track").get_meta("harbour_tunnel_receiver")
	var a: SpotLight3D = car.visual_root.get_node("Headlight")
	var b: SpotLight3D = rival.visual_root.get_node("RivalHeadlight")
	check(a.spot_range == (55. if dusk else 88.), "player reach")
	check(a.spot_angle == (33. if dusk else 43.), "player aperture")
	check(b.spot_range == 30. and b.light_energy == 4., "rival settings")
	check(b.spot_angle == a.spot_angle, "rival aperture")
	print("LAMP PRESET ", GameConfig.time_of_day, " player ", a.spot_range, " rival ", b.spot_range)
	check((a.light_cull_mask | b.light_cull_mask) & GuiaScenery.SHELTERED_TIER == 0, "engine light on divided wall")
	root.msaa_3d = Viewport.MSAA_4X
	root.scaling_3d_scale = 1.
	root.set_canvas_cull_mask_bit(0, false)
	for child in main.get_children():
		if child is CanvasLayer:
			child.visible = false
	var d: float = float(main.get("lap_length"))-354. if GameConfig.reverse else 209.
	main.process_mode = Node.PROCESS_MODE_DISABLED
	# The race-side wall changes sides in the reversed chase camera.
	var side := -1.0 if GameConfig.reverse else 1.0
	car.reset_to_spawn(path.transform_at(d, side*1.15, .05))
	var pose := path.transform_at(d+7., -side*1.25, .05)
	pose.basis = pose.basis.rotated(pose.basis.y.normalized(), deg_to_rad(side*14.))
	rival.reset_to_spawn(pose)
	paused = true
	camera.snap_to_target()
	camera.fov = camera.chase_fov(0.)
	await readback(mat, a, b, "both")
	# Suppress *only* the engine contribution. Any remaining change must
	# come from the material, not from the much brighter road or barriers.
	# Keep time-dependent surface detail fixed during material-only captures.
	var speed := Engine.time_scale
	if dusk:
		Engine.time_scale = 0.
	var mask := a.light_cull_mask
	a.light_cull_mask = 0
	b.light_cull_mask = 0
	for i in 4:
		a.visible = (i & 1) != 0
		b.visible = (i & 2) != 0
		await readback(mat, a, b, ["off", "player", "rival", "pair"][i])
	if dusk:
		a.visible = false
		b.visible = false
		await readback(mat, a, b, "off2")
		Engine.time_scale = speed
		a.visible = true
		b.visible = true
	a.light_cull_mask = mask
	b.light_cull_mask = mask
	paused = false
	main.process_mode = Node.PROCESS_MODE_INHERIT
	main.call("restart_run")
	await readback(mat, a, b, "restart")
	check(b.global_position.distance_to(pose.origin)>50., "rival still at portal")
	for node in main.find_children("*", "AudioStreamPlayer*", true, false):
		if node.has_method("stop"):
			node.stop()
	main.queue_free()
	var until := Time.get_ticks_msec()+600
	while Time.get_ticks_msec() < until:
		OS.delay_msec(20)
		await process_frame
	print("SURVEY BEAMS errors ", failures)
	quit(int(failures>0))
