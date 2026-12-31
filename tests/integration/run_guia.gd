extends SceneTree
## Real fixed-step drives. Only run in a disposable profile, as for run_race_flow.
var errors := 0


func check(ok: bool, detail: String) -> void:
	if not ok:
		errors += 1
		push_error(detail)


func _initialize() -> void:
	if OS.get_environment("GUIA_TEST_PROFILE") != "isolated":
		push_error("Set up a disposable user:// profile before testing")
		quit(2)
		return
	run()


func run() -> void:
	check(GuiaScenery.reflection_image(GuiaScenery.PREFIX + "absent_facets.res") == null,
		"old Macau packs retain the skyline fallback")
	check(GuiaScenery.reflection_image(GuiaScenery.PREFIX + "light.res") == null,
		"unrelated resources are never decoded as domes")
	var def := TrackCatalog.get_def("TRK-15")
	check(def == TrackCatalog.MACAU, "special course lookup")
	check(TrackCatalog.selectable().count(def) == 1 and not TrackCatalog.every().has(def), "daily selection stays stable")
	for rev in [false, true]:
		var lap := TrackCatalog.build_path(def, rev)
		var path := TrackCatalog.build_race_path(def, rev)
		var race_def := TrackCatalog.reversed_def(def, lap.length) if rev else def
		var distances: Array[int] = []
		for corner in TrackBuilder.brake_corners(lap):
			if not TrackBuilder._lisboa_approach(lap,corner.x,race_def):
				continue
			for metres in TrackBuilder.BRAKE_BOARDS_M:
				if metres <= corner.y:
					distances.append(metres)
		check(distances == ([100,50] if rev else [150,100,50]), "Lisboa braking approach")
		print("LISBOA reverse ",rev," distances ",distances)
		check(absf(lap.length - 6097.0062) < 0.02 and lap.positions[0] == lap.positions[-1], "lap geometry")
		check(lap.widths.size() == lap.count() and path.widths.size() == path.count(), "width samples")
		check(lap.positions[11] == path.positions[path.count() - 21], "finish crosses the grid")
		var fail := 0
		for i in lap.count()-1:
			if not (lap.rail(i) >= 3.499 and lap.rail(i) <= 7.001 and lap.positions[i].distance_to(lap.positions[i+1]) < 2.1):
				fail += 1
			for side: int in [-1, 1]:
				var edge := lap.positions[i] + lap.right(i) * side * (lap.rail(i,side) - .9)
				if absi(i - lap.nearest_index(edge, i)) > 1:
					fail += 1
		check(fail == 0, "samples or arm jumps %d" % fail)
		for id: String in ["gt", "tofu"]:
			await drive(rev, id)
	# Keep the first day run on a cold scene. A throwaway night launch
	# here would advance the simulation clock before the baseline drive.
	for rev in [false, true]:
		await check_night(rev)
	print("GUIA errors ", errors)
	quit(1 if errors else 0)


func check_domes(scene: Node3D,rev: bool,night: bool) -> void:
	var sky := scene.get_node("Track").get_meta("guia_domes",null) as ImageTexture
	check(sky != null and sky.get_format()==Image.FORMAT_RGBA8 and sky.get_size()==Vector2(2304,1536),
		"one 48 by 32 sheet of world domes")
	if sky == null:
		return
	var book := "lit_facets.res" if night else "facets.res"
	var source := GuiaScenery.reflection_image(GuiaScenery.PREFIX+book)
	check(source != null and not source.has_mipmaps() and source.get_size()==Vector2i(sky.get_size()),
		"separate flat day and night atlases")
	var car: ArcadeCar = scene.get("car")
	var coats: Array = car.get("_coats")
	check(not coats.is_empty(),"car receives reflections")
	var pitch: float = scene.get("lap_length") * (-1.0 if rev else 1.0) / 1536.0
	for material: ShaderMaterial in coats:
		check(material.get_shader_parameter("guia_domes")==sky,"all passes share the route atlas")
		check(material.get_shader_parameter("guia_crossings")==GuiaScenery.CROSSINGS and
			material.get_shader_parameter("guia_span")==GuiaScenery.DECK,"match both flyovers in world space")
		check(is_equal_approx(material.get_shader_parameter("guia_pitch"),pitch),"use physical lap, not run-out")
	check(absf(absf(pitch)*1536.0-6097.0062)<.02,"reflection stations close at timing seam")


func check_night(rev: bool) -> void:
	GameConfig.track_id = "TRK-15"
	GameConfig.car_id = "gt"
	GameConfig.reverse = rev
	GameConfig.time_of_day = "night"
	GameConfig.set_mode_index(0)
	var scene: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	check_domes(scene,rev,true)
	var facade := scene.get_node("Track").get_meta("guia_facade") as MeshInstance3D
	var district := facade.material_override as ShaderMaterial
	var texture := district.get_shader_parameter("arcade_light") as ImageTexture
	check(district.get_shader_parameter("night") and texture != null and texture.get_size() == Vector2(1536,1536)
		and texture.get_format() == Image.FORMAT_RG8, "Guia night must bind the two-channel portico chart")
	var source := load(GuiaScenery.PREFIX + "porches.res") as Image
	check(source != null and source.get_format() == Image.FORMAT_RG8 and not source.has_mipmaps(), "night chart format")
	print("NIGHT reverse ", rev, " RG8 atlas ", texture.get_size() if texture else Vector2.ZERO)
	scene.queue_free()
	await process_frame


func drive(rev: bool, id: String) -> void:
	GameConfig.track_id = "TRK-15"
	GameConfig.reverse = rev
	GameConfig.car_id = id
	GameConfig.time_of_day = "day"
	GameConfig.set_mode_index(0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	check_domes(main,rev,false)
	var path: TrackPath = main.get("track_path")
	var car: ArcadeCar = main.get("car")
	var director: RaceDirector = main.get("director")
	var track := main.get_node("Track")
	var crowd := track.get_meta("guia_crowd", false) as MultiMeshInstance3D
	check(crowd != null and crowd.multimesh.use_custom_data and crowd.multimesh.use_colors
		and crowd.multimesh.instance_count > 0 and crowd.visibility_range_end == 255.0,
		"warm one real animated crowd batch without extending its draw distance")
	check(track.has_meta("street_roofs"), "Guia reflection map installed")
	var facade := (track.get_meta("guia_facade") as MeshInstance3D).material_override as ShaderMaterial
	var field_chart := facade.get_shader_parameter("arcade_light") as ImageTexture
	check(field_chart!=null and field_chart.get_size()==Vector2(1536,1536) and field_chart.get_format()==Image.FORMAT_RGBA8,"courtyard visibility chart")
	if id == "gt":
		var pane := car.get_meta("gt_glass_base", null) as BaseMaterial3D
		check(pane != null and is_zero_approx(pane.metallic) and pane.metallic_specular <= .025
			and pane.next_pass == car.get_meta("back_glass", null), "direct glare limited on the active GT pane")
	else:
		check(not car.has_meta("gt_glass_base"), "no GT glazing override on the other car")
	if track.has_meta("street_roofs"):
		var field: Vector4 = track.get_meta("street_uv")
		var roofs: Texture2D = track.get_meta("street_roofs")
		var road: ShaderMaterial = track.get_meta("road_material")
		check(absf(float(road.get_shader_parameter("grid_metres"))-22.0) < .001, "painted grid at the timer")
		check(road.get_shader_parameter("street_roofs") == roofs, "wet road samples city geometry")
		check(road.get_shader_parameter("street_uv") == field, "wet road projection")
		check(road.get_shader_parameter("street_relief") == true, "reflect hillside relative to local ground")
		var barrier: ShaderMaterial = track.get_meta("rail_material")
		check(barrier.get_shader_parameter("road_shade") == road.get_shader_parameter("road_shade")
			and barrier.get_shader_parameter("shade_layout") == road.get_shader_parameter("shade_layout"),
			"guardrail and road share city cover and race direction")
		# Check the initial frame before a quality toggle can repair it.
		var cover: Variant = barrier.get_shader_parameter("cast_weight")
		check(cover != null and cover > 0., "cold start gives the rail static building shade")
		check(car.get("_sun_cast") > 0., "cold start gives the car static building shade")
		var sun_path := bool(main.get("shadows_on"))
		var shadow: ShaderMaterial = car.get("_contact")
		for live: bool in [true,false]:
			main.call("set_shadows",live)
			check(main.call("_uses_road_sun") and main.get("_sun_map")!=null,"Guia shade on both quality profiles")
			check(car.get("_sun_cast")>0.,"static shadows reach the vehicle")
			check((shadow.get_shader_parameter("cast_strength")>0.)!=live,"only one car shadow")
			check((road.get_shader_parameter("shade_layout") as Vector2).x!=0.,"daytime street atlas")
			check(barrier.get_shader_parameter("cast_weight") > 0., "Guia city shade reaches both rail profiles")
			check((road.get_shader_parameter("rail_cast") > 0.) != live, "only one rail shadow on road")
		var lighting: Dictionary = main.get("theme")
		var original := lighting.duplicate()
		for flag: String in ["rain", "shadows"]:
			lighting[flag] = flag == "rain"
			for live: bool in [true, false]:
				main.call("set_shadows", live)
				check(is_zero_approx(barrier.get_shader_parameter("cast_weight")), "no sunlight on wet or unlit rails")
			if original.has(flag):
				lighting[flag] = original[flag]
			else:
				lighting.erase(flag)
		main.call("set_shadows",sun_path)
		var coats: Array = car.get("_coats")
		check(not coats.is_empty(), "car has reflection receivers")
		for coat: ShaderMaterial in coats:
			check(coat.get_shader_parameter("street_roofs") == roofs, "car uses road skyline")
			check(coat.get_shader_parameter("street_uv") == field, "car uses road coordinates")
			check(coat.get_shader_parameter("street_relief") == true, "car matches hillside")
		for point: Vector3 in path.positions:
			var uv := (Vector2(point.x,point.z) - Vector2(field.x,field.y)) * Vector2(field.z,field.w)
			if not Rect2(.03,.05,.94,.90).has_point(uv):
				check(false, "skyline covers road and both verges")
				break
	var paint := main.get_node("Track/LisboaMarkings") as MeshInstance3D
	var finish := paint.material_override as ShaderMaterial
	check(finish != null and finish.get_shader_parameter("city_roofs") == track.get_meta("street_roofs"), "paint receives same district light")
	var bounds := paint.get_aabb()
	# for_race appends 62 m of run-out. Anchor the visual check to the
	# forward lap independently of the car's direction and timing path.
	var lap := TrackCatalog.build_path(TrackCatalog.MACAU)
	check_screen(track, lap)
	var apex := lap.positions[lap.index_at(1850.0)]
	check(bounds.grow(.5).has_point(apex), "Lisboa markings anchored at apex")
	check(paint.get_child_count() == 0 and bounds.size.length() < 110.0, "local decorative mesh only")
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	var lights := main.get_node("Track/GridLights") as MultiMeshInstance3D
	var stages: Array[int] = []
	check(lights.multimesh.visible_instance_count == 2, "initial lights")
	var lens := lights.transform.origin
	check(lens.distance_to(path.transform_at(76.0).origin) < .05, "signal is ahead on this direction")
	var gates: Array = track.get_meta("guia_gates", [])
	var length: float = main.get("lap_length")
	var targets := [76.0, 22.0, 22.0 + length / 3.0, 22.0 + 2.0 * length / 3.0]
	check(gates.size() == targets.size(), "start signal, flag and two sectors registered")
	for j in gates.size():
		var at := path.transform_at(targets[j])
		var point: Vector3 = gates[j].centre
		var rise: float = [5.9, 6.15, 4.725, 4.725][j]
		check(point.distance_to(at * Vector3(0, rise, 0)) < .01, "gate on raced path")
		var inverse: Transform3D = gates[j].local
		check((inverse * point).length() < .005 and
			absf(absf((inverse.basis * at.basis.z).z)-1.0) < .001,
			"full gate orientation including road slope")
		check(gates[j].bounds.z == [0.0, 2.0, 1.0, 1.0][j], "signal, finish and split materials")
	var seen := {}
	var previous := -2
	var worst := 0
	var min_clear := INF
	# Floor contact can remain true even when a seam throws the cabin
	# up by 25 cm for one frame. Sample the actual road below the car.
	var probe := PhysicsRayQueryParameters3D.new()
	probe.collision_mask = car.collision_mask
	probe.exclude = [car.get_rid()]
	var space := car.get_world_3d().direct_space_state
	var last_height := INF
	var rise := 0.
	var peak_gap := 0.
	var worst_tick := 0.
	var unexpected_air := 0
	var misses := 0
	var samples := 0
	var pin_samples := 0
	var lap_m := float(main.get("lap_length"))
	for step in 60 * 350:
		if director.phase == RaceDirector.Phase.FINISHED:
			break
		var seconds := director.countdown_number()
		if stages.is_empty() or stages.back() != seconds:
			stages.append(seconds)
			check(lights.multimesh.visible_instance_count == [0,6,4,2][seconds], "countdown %d" % seconds)
		if director.elapsed > .5:
			var s := driver.progress()
			var forward := lap_m-s if rev else s
			probe.from = car.global_position + Vector3.UP*.3
			probe.to = car.global_position - Vector3.UP*3.
			var hit := space.intersect_ray(probe)
			unexpected_air += int(not car.telemetry.on_ground)
			if hit.is_empty():
				misses += 1
			else:
				var gap := car.global_position.y - float(hit.position.y)
				var diff := absf(gap-last_height) if last_height != INF else 0.
				last_height = gap
				worst_tick = maxf(worst_tick, diff)
				samples += 1
				if forward > 4500. and forward < 4630.:
					pin_samples += 1
					rise = maxf(rise, diff)
					peak_gap = maxf(peak_gap, gap)
		var prev := driver.index
		main.call("_on_frame", driver.drive(car))
		worst = maxi(worst, absi(driver.index - prev))
		var lateral := (car.global_position - path.positions[driver.index]).dot(path.right(driver.index))
		min_clear = minf(min_clear, path.rail(driver.index,lateral) - absf(lateral) - car.spec.width * .5)
		var active: int = car.get("_near_gate")
		if previous != active:
			var coat: ShaderMaterial = car.get("_coats")[0]
			var panel: Vector4 = coat.get_shader_parameter("guia_gate")
			if active >= 0:
				check(panel == gates[active].bounds and coat.get_shader_parameter("guia_gate_local") == gates[active].local,
					"correct gate selected on approach")
				seen[active] = true
			elif previous >= 0:
				check(panel.w == 0.0, "clear distant gates after leaving")
			previous = active
		if step % 120 == 60:
			var anchor_id := int(car.get("_light_index"))
			var panels: Array = car.get("_coats")
			var station: Vector4 = panels[0].get_shader_parameter("road_anchor")
			check(anchor_id>=0 and absi(anchor_id-driver.index)<=3,"reflection follows its vehicle")
			check(Vector3(station.x,station.y,station.z).distance_to(path.positions[anchor_id])<.01,"world anchor")
			check(absf(station.w-fposmod(path.distance_at(anchor_id),main.get("lap_length")))<.01,"continuous station")
			var tangent := path.forward(anchor_id)
			var grade: float = panels[0].get_shader_parameter("guia_grade")
			check(absf(grade*Vector2(tangent.x,tangent.z).length()-tangent.y)<.0001,"probe elevation follows slope")
		await physics_frame
		await process_frame
	print("CONTACT ", id, " reverse ", rev, " samples ", samples, " Melco ", pin_samples,
		" peak m ",peak_gap," step m ",rise," full lap step m ",worst_tick," air ",unexpected_air," missed ",misses)
	check(samples>6000 and pin_samples>100 and misses==0 and unexpected_air==0,"uninterrupted road contact")
	check(peak_gap<.09 and rise<.06 and worst_tick<.06,"no chassis step over an inside edge")
	check(seen.size() == 4, "passed all four race frames")
	var key := TrackCatalog.run_key(TrackCatalog.MACAU, rev)
	print("PANELS ", key, " ", id, " gates ", seen.keys(), " signal ", gates[0].centre, " finish ", gates[1].centre)
	print("RUN ", key, " ", id, " time ", director.final_ms(), " valid ", director.valid, " splits ", director.splits_ms,
		" hits ", car.telemetry.wall_hits, " resets ", director.resets, " max step ", worst, " min lateral margin ", min_clear)
	check(director.phase == RaceDirector.Phase.FINISHED and director.valid and director.splits_ms.size() == 2, "complete lap")
	check(director.resets == 0 and car.telemetry.wall_hits == 0 and worst <= 2, "contact or discontinuity")
	check(SaveService.best_ms(key, id) > 0 and SaveService.best_ms(key, id) <= director.final_ms(), "saved best")
	check(stages == [3,2,1,0], "all start stages")
	check(lights.multimesh.visible_instance_count == 0, "lights out at finish")
	main.call("restart_run")
	check(lights.multimesh.visible_instance_count == 2, "restart lights")
	main.call("set_paused",true)
	var remaining := director.countdown_left
	for tick in 65:
		await process_frame
	check(director.countdown_left == remaining and lights.multimesh.visible_instance_count == 2, "paused start")
	main.call("set_paused",false)
	print("GRID ", stages, " restart ",lights.multimesh.visible_instance_count)
	check(director.next_checkpoint == 0 and director.splits_ms.is_empty() and director.timed_progress() == 0, "restart checkpoints")
	check(int(main.get("_progress_index")) == 11 and director.finish_s > 6118.0, "restart full distance")
	main.queue_free()
	await process_frame


func check_screen(track: Node, lap: TrackPath) -> void:
	# Physical fence positions use the same forward survey for both runs.
	var screen := track.get_node("CatchFence") as MeshInstance3D
	var net := screen.mesh.surface_get_arrays(0)
	var net_points: PackedVector3Array = net[Mesh.ARRAY_VERTEX]
	var net_indices: PackedInt32Array = net[Mesh.ARRAY_INDEX]
	var stations: PackedVector2Array = net[Mesh.ARRAY_TEX_UV]
	var frame_count := 0
	for frame: MultiMeshInstance3D in track.find_children("GuiaFence*","MultiMeshInstance3D",false,false):
		frame_count += frame.multimesh.instance_count
	var gaps := 0
	var shared := 0
	for vertex: int in net_indices:
		if vertex < 3*lap.count(): continue
		var station := stations[vertex].x
		if station > 4584. and station < 4620.: gaps += 1
		if station > 4568. and station <= 4584.: shared += 1
	check(gaps == 0 and shared >= 72 and frame_count > 2900, "Melco single upper fence, clear nose and steel post batches")
	check(net_points.size() == lap.count()*6, "two three-point safety screens")
	var miss := 0
	for i in lap.count():
		for side in 2:
			var start := (side*lap.count()+i)*3
			var toward := lap.right(i) * (-1.0 if side==0 else 1.0)
			var foot := net_points[start]-lap.positions[i]
			var elbow := net_points[start+1]-lap.positions[i]
			var lip := net_points[start+2]-lap.positions[i]
			var sign_side := -1. if side==0 else 1.
			var actual_width := lap.rail(i,sign_side)
			var rise := TrackCatalog.Melco.crossfall(lap,i)*sign_side*actual_width
			if absf(foot.dot(toward)-actual_width-.16) > .01 or absf(foot.y-rise-.80) > .01 or absf(elbow.y-rise-2.94) > .01 or absf(lip.y-rise-3.27) > .01 or lip.dot(toward)<actual_width-.11:
				miss += 1
	check(miss == 0, "outward supports, inward return, consistent grade and centre clearance")
	print("SCREEN posts ",frame_count," gap intrusions ",gaps," section errors ",miss)
