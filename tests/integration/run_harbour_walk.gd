extends SceneTree
## Exercise the real track, visibility, route clock and restart in an isolated home.

var errors := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("WALK FAIL ", what)
		errors += 1


func _initialize() -> void:
	if OS.get_environment("HK_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME")+"/"):
		quit(2)
		return
	if DisplayServer.get_name() == "headless":
		printerr("This test reads rendered MultiMesh transforms. Use gl_compatibility.")
		quit(2)
		return
	run.call_deferred()


func run() -> void:
	GameConfig.track_id = "TRK-16"
	GameConfig.car_id = "gt"
	GameConfig.reverse = OS.get_cmdline_user_args().has("rev")
	GameConfig.weather = "rain" if GameConfig.reverse else "clear"
	GameConfig.time_of_day = "night" if GameConfig.reverse else "day"
	GameConfig.set_mode_index(0)
	var game: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	while paused:
		await process_frame
	var track := game.get_node("Track")
	var walk := track.get_node_or_null("HarbourWalk")
	check(walk != null, "missing people at the harbour")
	if walk != null:
		await inspect(game, track, walk)
	for node in game.find_children("*", "AudioStreamPlayer*", true, false):
		if node.has_method("stop"):
			node.stop()
	paused = false
	game.queue_free()
	# Fixed-step frames can finish sooner than the real mixer buffer.
	var until := Time.get_ticks_msec() + 600
	while Time.get_ticks_msec() < until:
		OS.delay_msec(20)
		await process_frame
	print("HARBOUR WALK errors ", errors)
	quit(1 if errors else 0)


func check_quay_lamps() -> void:
	# Two heads 24 m apart. Check the centre of the dark gap and a row
	# 12 m landward, then use the same fixtures as vehicle road lights.
	var survey := StreetSurvey.new()
	survey.uv = Vector4(0., 0., 1. / 64., 1. / 64.)
	var size := Vector2i(32, 32)
	survey.frontage_rgba.resize(4 * size.x * size.y)
	var spot := 4 * (15 * size.x + 14)
	survey.frontage_rgba[spot + 1] = 71
	var source := PackedVector3Array([Vector3(17., 4.8, 31.), Vector3(41., 4.8, 31.)])
	survey.walkway_lamps = source
	var lights := WetLighting.new(ShaderMaterial.new(), Vector3.ONE, 64.)
	var quay := survey.lamp_chart(lights, size)
	var mid := quay.get_pixel(14, 15)
	var across := quay.get_pixel(14, 21)
	print("QUAY LIGHT centre, midpoint, edge ", quay.get_pixel(8,15).r, " ", mid.r, " ", across.r)
	check(quay.get_pixel(8,15).r > .99 and mid.r > .20 and mid.r < .45, "promenade has disconnected pools")
	check(across.r > .08 and across.r < mid.r and quay.get_pixel(14, 26).r == 0., "quay wash must reach the path and stop")
	check(mid.g8 == 71 and mid.b8 == 0 and mid.a8 == 0, "changed the shopfront channels")
	check(survey.frontage_rgba[spot] == 0 and lights.lamps.is_empty(), "mutated the stored atlas or wet road list")
	survey.walkway_lamps = PackedVector3Array()
	lights.lamps = source
	var road := survey.lamp_chart(lights, size)
	check(road.get_pixel(14,15).r8 == 7 and road.get_pixel(14,21).r8 == 0 and road.get_pixel(8,15).r8 == 255, "road light profile changed")


func inspect(game: Node, track: Node, walk: Node) -> void:
	check(walk.get_child_count() == 3, "three visible areas")
	check_quay_lamps()
	var beam := game.get("_headlight") as SpotLight3D
	var paving := (track.get_node("terrain0") as MeshInstance3D).material_override as ShaderMaterial
	var road := track.get_meta("road_material") as ShaderMaterial
	var sheet = paving.get_shader_parameter("rain_sheet")
	if GameConfig.weather == "rain":
		check(sheet != null and sheet == road.get_shader_parameter("puddles") and sheet > .0, "water film missing beyond the race wall")
		check(paving.get_shader_parameter("city_roofs") == road.get_shader_parameter("street_roofs"), "off-course roof chart")
		check(paving.get_shader_parameter("deck") == road.get_shader_parameter("reflection_sky"), "off-course weather sky")
	else:
		check(sheet == null or sheet == 0., "dry paving must not reflect wet streets")
	inspect_bus(game, track)
	var total := 0
	var faces := 0
	var shared: Mesh
	for item: MultiMeshInstance3D in walk.get_children():
		var mm := item.multimesh
		if not shared:
			shared = mm.mesh
			check(track.get_meta("survey_warm").has(item), "first area warms both materials")
		check(mm.mesh == shared and mm.mesh.get_surface_count() == 2, "shared figure and contact patch")
		if beam:
			check((beam.light_cull_mask & item.layers) == 0, "road cone spills through the continuous race wall")
		check(mm.instance_count == [3, 5, 2][item.get_index()], "shop, waterfront and east groups")
		check(mm.use_custom_data, "instance gait")
		check(mm.use_colors, "explicit clothing tint")
		for i in mm.instance_count:
			check(mm.get_instance_color(i).is_equal_approx(Color.WHITE), "no black silhouettes")
		check(item.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no duplicate shadow map pass")
		total += mm.instance_count
		for k in mm.mesh.get_surface_count():
			faces += mm.instance_count * mm.mesh.surface_get_array_index_len(k) / 3
	check(total == 10 and faces >= 5400 and faces <= 5600, "ten people in the geometry budget")
	var array := shared.surface_get_arrays(0)
	var positions: PackedVector3Array = array[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = array[Mesh.ARRAY_TEX_UV]
	var lifted := 0
	var dome := 0
	var rod := 0
	var rim := 0.
	var hem := INF
	var cuff_depth := 0.
	var shin_depth := 0.
	var shoe_span := 0.
	var coat_depth := 0.
	var peak := 0.
	var grip := Vector3.ZERO
	var shaft_base := Vector3.ZERO
	var shaft_tip := Vector3.ZERO
	var handles := 0
	for i in positions.size():
		var p := positions[i]
		var uv := uvs[i]
		peak = maxf(peak,p.y)
		if absf(absf(uv.y)-2.)<.01:
			if absf(p.y-.125)<.001:
				cuff_depth = maxf(cuff_depth, absf(p.z))
			if absf(p.y-.309)<.001:
				shin_depth = maxf(shin_depth, absf(p.z-.01))
			if is_zero_approx(p.y):
				shoe_span = maxf(shoe_span, absf(p.z+.053))
		if is_zero_approx(uv.y) and absf(uv.x-1.)<.01:
			hem = minf(hem, p.y)
			if p.y<.78:
				coat_depth = maxf(coat_depth, absf(p.z))
		if uv.y>3.5 and uv.x<8.5:
			lifted += 1
			if absf(p.y-1.24)<.04 and p.z<-.18:
				grip += p
				handles += 1
		if uv.x>9.5:
			dome += 1
			rim = maxf(rim,Vector2(p.x,p.z).length())
		elif uv.x>8.5:
			rod += 1
			if p.y < 1.4:
				shaft_base += p / 3.
			else:
				shaft_tip += p / 3.
	check(absf(shoe_span-.121)<.001, "same grounded soles in both outfits")
	if GameConfig.weather=="rain":
		check(cuff_depth>.075 and cuff_depth<.10 and shin_depth>.08 and shin_depth<.104, "storm over-trousers cover the ankle")
		check(hem >= .66 and hem <= .76 and coat_depth > .18, "storm coat covers the hips")
		check(lifted > 12 and dome >= 17 and rod == 6, "rain requires a separate wrist, shaft and canopy")
		grip /= maxi(1, handles)
		var nearest := Geometry3D.get_closest_point_to_segment(grip, shaft_base, shaft_tip)
		check(handles > 0 and nearest.distance_to(grip) < .03, "shaft passes through the raised hand")
		check(absf(shaft_tip.y - peak) < .012, "umbrella shaft reaches the crown")
		# Shoulder scaling and sway still fit the 1 m obstacle and 2 m person
		# clearances checked over the whole path, including turns and pauses.
		check(rim > .52 and rim * 1.052 + .06 < .80 and peak > 1.95 and peak + .024 < 2.10, "adult umbrella dimensions")
	else:
		check(cuff_depth<.055 and shin_depth<.071, "dry tapered trousers")
		check(hem > .92 and hem < .97 and coat_depth == 0., "dry shirt length")
		check(lifted==0 and rod==0 and dome==0 and peak<1.80, "dry street keeps normal arms and daypack")
	print("WEATHER GEAR ",GameConfig.weather," shaft ", rod, " canopy ",dome, " radius ",rim," top ",peak)
	var first := walk.get_child(0) as MultiMeshInstance3D
	var mm := first.multimesh
	var origin := mm.custom_aabb.get_center()
	walk.call("pose", origin, 0.)
	var start := mm.get_instance_transform(0)
	var moving := false
	var braking := false
	var left_steps := 0
	var right_steps := 0
	var slipped := 0
	var jumps := 0
	var last := start
	for i in range(1, 5401):
		walk.call("pose", origin, float(i) / 60.)
		var a := mm.get_instance_transform(0)
		if a.origin.distance_to(last.origin) > .04:
			jumps += 1
		moving = moving or a.origin.distance_to(start.origin) > 1.
		var gait := mm.get_instance_custom_data(0)
		# Custom alpha carries two signals. A negative arrival step must
		# never pass the stationary pivot check by itself.
		if gait.g > 0.:
			braking = braking or gait.a < -.08
		elif absf(gait.a) > .12 and absf(gait.a) < .88:
			var yaw := angle_difference(atan2(last.basis.z.x, last.basis.z.z),
					atan2(a.basis.z.x, a.basis.z.z))
			if yaw * gait.a <= 0. or a.origin.distance_to(last.origin) > .001:
				slipped += 1
			if gait.a < 0.:
				left_steps += 1
			else:
				right_steps += 1
		last = a
	check(moving and jumps == 0, "continuous stride")
	check(braking, "planted arrival step")
	check(left_steps >= 24 and right_steps >= 24 and slipped == 0, "stationary pivots in both directions")
	walk.call("pose", origin, 0.)
	check(mm.get_instance_transform(0).is_equal_approx(start), "deterministic reset")
	var near := 0
	for group: MultiMeshInstance3D in walk.get_children():
		near += int(group.visible)
	check(near == 1, "off-screen batches culled at the start")
	walk.call("pose", Vector3(431,4,-195), 13.)
	check(not first.visible and (walk.get_child(1) as Node3D).visible, "promenade takes over")
	game.call("restart_run")
	await process_frame
	for i in 44:
		await process_frame
	var current := mm.get_instance_transform(0)
	check(first.visible, "actual race restored start group")
	game.call("toggle_pause")
	check(paused and game.get("hud").pause_panel.visible, "pause menu stops local clock")
	for i in 10:
		await process_frame
	check(mm.get_instance_transform(0).is_equal_approx(current), "pause freezes posture")
	game.get("hud").resume_button.pressed.emit()
	check(not paused and not game.get("hud").pause_panel.visible, "resume button closes menu")
	for i in 125:
		await process_frame
	check(not mm.get_instance_transform(0).is_equal_approx(current), "resume advances posture")
	await check_flag(game, mm)
	print("WALK CHECK reverse ", GameConfig.reverse, " people ", total, " triangles ", faces,
			" jumps ", jumps, " braking ", braking,
			" pivot frames ", left_steps, "/", right_steps, " slips ", slipped)


func check_flag(game: Node, mm: MultiMesh) -> void:
	var director: RaceDirector = game.get("director")
	for i in 240:
		if director.phase == RaceDirector.Phase.RUNNING:
			break
		await process_frame
	check(director.phase == RaceDirector.Phase.RUNNING, "countdown enters race")
	director.abort()  # Real FINISHED signal without recording a time.
	var stamp: float = game.get("_pavement_s")
	var posture := mm.get_instance_transform(0)
	var step := mm.get_instance_custom_data(0)
	for i in 24:
		await process_frame
	check(director.phase == RaceDirector.Phase.FINISHED, "results active")
	check(is_equal_approx(game.get("_pavement_s"), stamp), "flag stops street clock")
	check(mm.get_instance_transform(0).is_equal_approx(posture), "flag stops street motion")
	check(mm.get_instance_custom_data(0).is_equal_approx(step), "flag holds foot phase")
	game.call("restart_run")
	check(director.phase == RaceDirector.Phase.COUNTDOWN, "restart after results")
	check(is_equal_approx(game.get("_pavement_s"), -RaceDirector.COUNTDOWN_S), "restart resets street clock")
	for i in 12:
		await process_frame
	var now: float = game.get("_pavement_s")
	check(now < 0. and now > -RaceDirector.COUNTDOWN_S, "next countdown already animates")
	check(not mm.get_instance_transform(0).is_equal_approx(posture), "restart replaces last pose")


func inspect_bus(game: Node, track: Node) -> void:
	var triangles := 0
	for key: String in ["sightseeing", "standing_shadow"]:
		var batch := track.get_node_or_null(key + "0") as MeshInstance3D
		check(batch != null, key + " installed")
		if not batch:
			continue
		check(track.get_node_or_null(key + "1") == null, "single cell for " + key)
		check(batch.mesh and batch.mesh.get_surface_count() == 1, "single surface for " + key)
		check(batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no additional shadow pass")
		check(track.get_meta("survey_warm").has(batch), "warm real " + key)
		check(batch.visibility_range_end >= 380. and batch.visibility_range_end < 410., "limited range")
		var mat := batch.material_override as ShaderMaterial
		check(mat.shader.resource_path.ends_with("/" + key + ".gdshader"), key + " shader")
		check(mat.get_shader_parameter("to_sun").is_normalized(), "survey sun direction")
		check(mat.get_shader_parameter("city_roofs") != null, "same roof field")
		if key == "sightseeing":
			if GameConfig.reverse:
				var beam := game.get("_headlight") as SpotLight3D
				check(beam and (beam.light_cull_mask & batch.layers) == 0, "median shields bus from low beams")
			check(mat.get_shader_parameter("night") == GameConfig.reverse, "test theme reaches glass")
			check(mat.get_shader_parameter("wet") == GameConfig.reverse, "test weather reaches paint")
		else:
			check(mat.get_shader_parameter("wet") == GameConfig.reverse, "rain reaches ground patch")
			check(mat.get_shader_parameter("lamps_on") == GameConfig.reverse, "running light pools at night")
			var shade: float = mat.get_shader_parameter("cast_strength")
			check(is_zero_approx(shade) if GameConfig.reverse else shade > .2, "no solar shadow at night")
		triangles += batch.mesh.surface_get_array_index_len(0) / 3
	check(triangles < 9001 and triangles > 3000, "bus triangle budget")
	print("QUAY CHECK triangles ", triangles)
	check_tree_spacing()


func check_tree_spacing() -> void:
	# Project the actual crowns and reserve the maximum local wind offsets.
	# A gap along either bus axis separates the entire triangles, even if
	# the broad canopy and the vehicle roof are at the same height.
	var field := load("res://game/assets/models/trk16_woods.res") as TreeField
	var library := load(Grove.LIBRARY) as MeshLibrary
	var crown := library.get_item_mesh(Grove.CROWN)
	var centre := Vector3(475.94248, 4.265, -170.48619)
	var bus_right := Vector3(-.73491, 0., -.67817)
	var bus_back := Vector3(.67817, 0., -.73491)
	var gap := INF
	var count := 0
	for i in field.instance_count():
		var placement := field.transform_at(i)
		var to_tree := placement.origin - centre
		if to_tree.length_squared() > 25.0 * 25.0:
			continue
		var along := bus_back * signf(to_tree.dot(bus_back))
		var across := bus_right * signf(to_tree.dot(bus_right))
		var dx := INF
		var dz := INF
		for surface in crown.get_surface_count():
			var vertices: PackedVector3Array = crown.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for p in vertices:
				var offset: Vector3 = placement * p - centre
				dx = minf(dx, offset.dot(across) - 1.275)
				dz = minf(dz, offset.dot(along) - 6.)
		var wind := .014 * maxf(placement.basis.x.length(), placement.basis.z.length())
		gap = minf(gap, maxf(dx, dz) - wind)
		count += 1
	check(count >= 4 and gap > .1, "tree crowns clear upper deck including wind")
	print("QUAY CROWNS count ", count, " lower bound m ", gap)
