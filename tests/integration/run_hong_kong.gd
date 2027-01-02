extends SceneTree
## Drive production scenes with a disposable profile. Use --fixed-fps 60.
var errors := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		errors += 1


func _initialize() -> void:
	if OS.get_environment("HK_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME") + "/"):
		push_error("A disposable test profile is required")
		quit(2)
		return
	run.call_deferred()


func run() -> void:
	var flags := OS.get_cmdline_user_args()
	if flags.has("scenery") and DisplayServer.get_name()=="headless":
		push_error("Scenery validation needs a renderer to read back MultiMesh transforms")
		quit(2)
		return
	for key: String in ["TRK-16", "TRK-17"]:
		if (flags.has("TRK-16") or flags.has("TRK-17")) and not flags.has(key):
			continue
		var def := TrackCatalog.get_def(key)
		check(def.id == key and TrackCatalog.selectable().count(def) == 1 and not TrackCatalog.every().has(def), key + " special selection")
		if key != def.id:
			continue
		var road := TrackCatalog.build_path(def)
		var opposite := TrackCatalog.build_path(def, true)
		var n := road.count()
		var loop := key == "TRK-16"
		check(road.length > (2600 if loop else 11300) and road.length < (2750 if loop else 11450), "length")
		check((road.positions[0] == road.positions[-1]) == loop, "closed vs point to point")
		check(road.widths.size() == n and n == opposite.count(), "full survey")
		var posts := road.lamp_posts
		check(posts.size()==(73 if loop else 413) and posts.size()==opposite.lamp_posts.size(), "lamp survey")
		for i in posts.size():
			var here := posts[i]
			var there := opposite.lamp_posts[-1-i]
			var ix := int(here.x)
			check(ix+int(there.x)==n-1 and here.y==-there.y, "reverse street lighting")
			check(absf(here.y)>road.rail(ix), "lamp shaft clear of the road")
		var low := INF
		var high := -INF
		for i in n:
			var j := n - i - 1
			check(road.positions[i] == opposite.positions[j] and road.rail(i) == opposite.rail(j) and road.curvature[i] == -opposite.curvature[j], "reverse geography")
			check(road.right(i).dot(opposite.right(j)) < -.999, "reverse width axis")
			check(road.rail(i) >= 3.2 and road.rail(i) <= 7.31, "clearance")
			if i:
				check(road.positions[i].distance_to(road.positions[i-1]) < 2.1, "seam")
			low = minf(low,road.positions[i].y)
			high = maxf(high,road.positions[i].y)
		check(low < -5.6 if loop else absf(high - 478.65) < 1.5, "underpass or ridge")
		for reverse in [false,true]:
			var path := TrackCatalog.build_race_path(def,reverse)
			var physical := opposite if reverse else road
			check(path.widths.size() == path.count(), "race widths")
			check(path.count() == n + (31 if loop else 0), "finish runout")
			check(path.positions[0] == physical.positions[0] and path.positions[n-1] == physical.positions[-1], "no unintended wrap")
			check(path.positions[-21] == (physical.positions[11] if loop else physical.positions[-21]), "timing line")
			print("GEOMETRY ",key, " reverse ",reverse," road ",physical.length," race ",path.length," height ",low," ... ",high)
			if flags.has("geometry") or (flags.has("forward") and reverse) or (flags.has("reverse") and not reverse):
				continue
			await drive(def,reverse,"tofu" if flags.has("tofu") else "gt")
	# At --fixed-fps, the simulated delay when leaving a scene can be
	# shorter than a real mixer buffer. Drain stopped WAV playbacks before
	# destroying the test engine, outside the measured driving interval.
	if not flags.has("geometry"):
		var until := Time.get_ticks_msec() + 600
		while Time.get_ticks_msec() < until:
			OS.delay_msec(20)
			await process_frame
	print("HONG KONG errors ",errors)
	quit(1 if errors else 0)


func drive(def: Dictionary, rev: bool, id: String) -> void:
	GameConfig.track_id = def.id
	GameConfig.reverse = rev
	GameConfig.car_id = id
	var wet := OS.get_cmdline_user_args().has("rain")
	var dawn := OS.get_cmdline_user_args().has("dawn") and not wet
	GameConfig.time_of_day = "night" if wet else "dawn" if dawn else "day"
	GameConfig.weather = "rain" if wet else ""
	GameConfig.set_mode_index(0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	while paused:
		await process_frame
	var path: TrackPath = main.get("track_path")
	var car: ArcadeCar = main.get("car")
	var director: RaceDirector = main.get("director")
	var track := main.get_node("Track")
	var harbour: bool = def.id=="TRK-16"
	var surface := track.get_meta("road_material") as ShaderMaterial
	check(surface.get_shader_parameter("hk_route")== (1 if harbour else 2), "road class")
	check(surface.get_shader_parameter("hk_ink") is ImageTexture, "lane markings")
	if harbour:
		var ink := surface.get_shader_parameter("hk_ink") as ImageTexture
		check(ink.get_width()==1968 and (ink.get_height()-8)%88==0, "sparse junction atlas layout")
		var paving := (track.get_node("terrain0") as MeshInstance3D).material_override as ShaderMaterial
		var tunnel := (track.get_node("tunnel0") as MeshInstance3D).material_override as ShaderMaterial
		var divider := track.get_meta("rail_material") as ShaderMaterial
		check(track.has_meta("harbour_tunnel_receiver")== (wet or dawn), "cut off the beam on the Salisbury Road walls")
		if track.has_meta("harbour_tunnel_receiver"):
			check(track.get_meta("harbour_tunnel_receiver")==tunnel, "tunnel receives dipped lights")
			check(track.get_meta("survey_warm").has(track.get_node("tunnel0")), "warm dipped ramp before GO")
		check(divider.get_shader_parameter("harbour_twilight")==tunnel.get_shader_parameter("twilight")
				and tunnel.get_shader_parameter("twilight")==surface.get_shader_parameter("twilight"),
				"one horizon colour at the Salisbury Road openings")
		var chamber = tunnel.get_shader_parameter("salisbury_portals")
		check(chamber is Vector4, "shared exposure datum on the tunnel")
		if chamber is Vector4:
			check(chamber==surface.get_shader_parameter("salisbury_portals")
					and chamber==divider.get_shader_parameter("salisbury_portals"), "shared exposure on the two lanes")
			var axis := Vector2(chamber.x, chamber.y)
			check(is_equal_approx(axis.length(), 1.)
					and absf(chamber.w+chamber.z-128.42)<1., "bounded adaptation span")
			for entry in [225.345,353.765]:
				# The full race path includes a runoff beyond the timing line.
				var at := path.transform_at(main.get("lap_length")-entry if rev else entry).origin
				var d := Vector2(at.x,at.z).dot(axis)
				check(absf(d+chamber.z if entry<300. else d-chamber.w)<.15,
						"camera passes the physical portal in either direction")
		for receiver: ShaderMaterial in [paving,tunnel]:
			check(receiver.get_shader_parameter("carriageway")==surface.get_shader_parameter("albedo_tex"),
					"same aggregate on both carriageways")
			check(receiver.get_shader_parameter("asphalt_tint")==surface.get_shader_parameter("albedo_tint"),
					"same asphalt tint on both carriageways")
		var grove := track.get_node("HarbourTree").get_child(0) as MultiMeshInstance3D
		var canopy := grove.material_override as ShaderMaterial
		if wet:
			var field := paving.get_shader_parameter("city_lamps") as ImageTexture
			check(field != null and field.get_format()==Image.FORMAT_RGBA8, "waterfront colour field")
			check(field != null and field==canopy.get_shader_parameter("street_halo"), "shared waterfront lighting")
		for receiver: ShaderMaterial in [paving,canopy]:
			check(receiver.get_shader_parameter("harbour_lamps")==wet, "night-only waterfront bounce")
		check(not track.has_meta("twisk_facade_receiver"), "harbour has no extra moving fill")
		check(not track.has_meta("twisk_beam_receiver") and not track.has_meta("crown_map"), "no mountain cover on harbour")
	else:
		var grove := track.get_node("TwiskTree").get_child(0) as MultiMeshInstance3D
		var brush := track.get_node("Understory").get_child(0) as MultiMeshInstance3D
		var leaves := grove.material_override as ShaderMaterial
		var earth := (track.get_node("terrain0") as MeshInstance3D).material_override as ShaderMaterial
		check(leaves.get_shader_parameter("twisk")==true and leaves==brush.material_override, "shared mountain leaf light")
		check(grove.multimesh.mesh.resource_name=="TwiskBroadleaf" and brush.multimesh.mesh.resource_name=="TwiskBrush", "surveyed broadleaf and understory")
		for map: String in ["bedrock","woodland"]:
			check(earth.get_shader_parameter(map) is ImageTexture, "relief "+map)
		var cover := track.get_meta("crown_map") as Texture2D
		check(cover!=null and surface.get_shader_parameter("crown_map")==cover and cover.has_meta("leaves"), "crown cover on asphalt and clearcoat")
		check(track.get_meta("crown_uv")==cover.get_meta("projection") and surface.get_shader_parameter("crown_uv")==track.get_meta("crown_uv"), "same sky projection")
		check(track.has_meta("twisk_beam_receiver")== (wet or dawn), "player beam at dawn or night")
		check(track.has_meta("twisk_facade_receiver")== (wet or dawn), "low beam on Twisk buildings only")
		check((leaves.get_shader_parameter("street_halo") is ImageTexture)==wet,"rain-only street lighting")
	check(track.has_meta("road_sun") != wet, "surveyed sun only in clear daylight")
	check(track.has_meta("street_roofs")==harbour and track.has_meta("twisk")!=harbour, "one local environment")
	var poles := track.get_node("LampPoles") as MultiMeshInstance3D
	var heads := track.get_node("LampHeads") as MultiMeshInstance3D
	var count := heads.multimesh.instance_count
	# Each surveyed light uses one upright, one arm and one lens. A few
	# complete assemblies are left out to keep the route signs legible.
	check(poles.multimesh.instance_count==count*2 and count>(56 if harbour else 357), "lamp assemblies")
	# Godot's dummy backend drops MultiMesh transforms. A separate GL pass
	# verifies the physical locations on all four scene/direction pairs.
	if DisplayServer.get_name()!="headless":
		var physical := TrackCatalog.build_path(def,rev)
		var cursor := 0
		var lift := 8.6 if harbour else 6.7
		var ramp_mounts := 0
		for i in count:
			var shaft := poles.multimesh.get_instance_transform(2*i).origin
			var arm := poles.multimesh.get_instance_transform(2*i+1).origin
			var lens := heads.multimesh.get_instance_transform(i).origin
			var foot := shaft-Vector3.UP*(lift-.78)*.5
			var found := false
			while cursor < physical.lamp_posts.size():
				var lamp := physical.lamp_posts[cursor]
				cursor += 1
				var ix := int(lamp.x)
				var point := physical.positions[ix]+physical.right(ix)*lamp.y
				if point.distance_to(foot)<.005:
					if harbour:
						var at := physical.distance_at(ix)
						if rev:
							at = physical.length - at
						if at > 112. and at < 465.:
							var median := lamp.y * (-1. if rev else 1.) - physical.rail(ix)
							check(median > .14 and median < .25, "post stays on median cap")
							check(at < 221. or at > 358., "open ramps, clear of roof")
							ramp_mounts += 1
					found = true
					break
			check(found and arm.distance_to(((foot+Vector3.UP*lift)+lens)*.5)<.005, "mounted light at mapped position")
		if harbour:
			print("LOWER ROAD mounted ramp lamps ", ramp_mounts)
			check(ramp_mounts == 7, "surveyed open-ramp lamps actually drawn")
		if not harbour and wet:
			var leaves: ShaderMaterial = track.get_meta("twisk_beam_receiver")
			var halo := (leaves.get_shader_parameter("street_halo") as ImageTexture).get_image()
			var grid: Vector4 = leaves.get_shader_parameter("halo_uv")
			var walls := track.get_meta("twisk_facade_receiver") as ShaderMaterial
			check(walls.get_shader_parameter("city_lamps")==leaves.get_shader_parameter("street_halo")
					and walls.get_shader_parameter("verge_uv")==grid,"canopy and houses share built lamps")
			check((track.get_meta("wet_lighting") as WetLighting).lamps.size()==count, "same mounted lamps on wet road")
			for i in count:
				var p := heads.multimesh.get_instance_transform(i).origin
				var uv := (Vector2(p.x,p.z)-Vector2(grid.x,grid.y))*Vector2(grid.z,grid.w)
				var pixel := Vector2i((uv*Vector2(halo.get_size())).floor())
				var spot := halo.get_pixelv(pixel)
				check(spot.r>.98 and absf(spot.a*512.-p.y)<2.1, "mapped lens intensity and mPD")
		if harbour and (wet or dawn) and track.has_meta("harbour_tunnel_receiver"):
			await RenderingServer.frame_post_draw
			var lining: ShaderMaterial = track.get_meta("harbour_tunnel_receiver")
			var beam := main.get("_headlight") as SpotLight3D
			var pose: Vector4 = lining.get_shader_parameter("beam_lens")
			var axis: Vector4 = lining.get_shader_parameter("beam_axis")
			check((beam.light_cull_mask & GuiaScenery.SHELTERED_TIER)==0, "no second cone on the tunnel")
			check(Vector3(pose.x,pose.y,pose.z).distance_to(beam.global_position)<.002
					and is_equal_approx(pose.w,beam.light_energy), "tunnel gets car light after suspension")
			check(Vector3(axis.x,axis.y,axis.z).dot(-beam.global_basis.z.normalized())>.999
					and is_equal_approx(lining.get_shader_parameter("beam_reach"),beam.spot_range),
					"tunnel beam direction and range")
		if not harbour and (wet or dawn):
			await RenderingServer.frame_post_draw
			var canopy: ShaderMaterial = track.get_meta("twisk_beam_receiver")
			var lens: Vector4 = canopy.get_shader_parameter("beam_lens")
			var beam := main.get("_headlight") as SpotLight3D
			var houses := track.get_meta("twisk_facade_receiver") as ShaderMaterial
			check(houses != canopy and (beam.light_cull_mask & GuiaScenery.SHELTERED_TIER)==0, "headlight skips unbounded facade lighting")
			var warm_wall := false
			var warm_street := false
			for batch: GeometryInstance3D in track.get_meta("survey_warm"):
				var mat := batch.material_override as ShaderMaterial
				if not mat or mat.shader != houses.shader:
					continue
				check(batch.visibility_range_end > 0., "restore normal visibility after warm-up")
				if mat == houses and not (batch.layers & beam.light_cull_mask):
					warm_wall = true
				elif mat != houses and (batch.layers & beam.light_cull_mask):
					warm_street = true
			check(warm_wall and warm_street, "warm both facade and street light variants before driving")
			for field: String in ["beam_lens","beam_up","beam_axis","beam_reach"]:
				check(houses.get_shader_parameter(field)==canopy.get_shader_parameter(field), "same car pose on the walls "+field)
			check(Vector3(lens.x,lens.y,lens.z).distance_to(beam.global_position)<.002 and is_equal_approx(lens.w,beam.light_energy),"applied car headlight")
		print("READBACK mounted lamps ",count)
	var batches := {}
	for child in track.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh!=null:
			var key := String(child.name).rstrip("0123456789")
			var cell := child as MeshInstance3D
			var cut: bool = key=="district" and track.has_meta("twisk_facade_receiver")
			if key in ["district","landmarks","street","terrain","hills"]:
				check(cell.layers == (GuiaScenery.SHELTERED_TIER if cut else 1), "layer "+key)
			if track.has_meta("twisk_facade_receiver"):
				check((cell.material_override==track.get_meta("twisk_facade_receiver"))==cut,"one beam "+key)
			if key=="tunnel":
				check(cell.layers == (GuiaScenery.SHELTERED_TIER if wet or dawn else 1), "tunnel light layer")
			if track.has_meta("harbour_tunnel_receiver"):
				check((cell.material_override==track.get_meta("harbour_tunnel_receiver"))==(key=="tunnel"),
						"localise the Salisbury beam "+key)
			batches[key]=batches.get(key,0)+1
	check(track.has_node("HarbourWalk") == harbour, "pedestrians only in Tsim Sha Tsui")
	for layer: String in ["sightseeing", "standing_shadow"]:
		check(batches.get(layer, 0) == (1 if harbour else 0), "quay layer " + layer)
	for layer: String in ["terrain","hills","district","street","landmarks","skyline","viaduct","structures","tunnel"]:
		check(batches.has(layer)==(harbour or layer in ["terrain","hills","district","street","landmarks"]), "baked geography "+layer)
	print("SCENE ",def.id," reverse ",rev," lamps ",count," districts ",batches.get("district",0)," landmarks ",batches.get("landmarks",0))
	if OS.get_cmdline_user_args().has("scenery"):
		for player in main.find_children("*","AudioStreamPlayer*",true,false):
			if player.has_method("stop"):
				player.stop()
		main.queue_free()
		await create_timer(.42,true).timeout
		return
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	var worst := 0
	var min_clear := INF
	var nearest := 0.
	var inside_samples := 0
	var visible_rain := 0
	var anchor_error := 0.
	var axis_error := 0.
	var wet_road := 0
	var span: Array = TrackCatalog.HARBOUR.tunnels[0]
	var drops := main.get("_rain") as CPUParticles3D
	var road := track.get_node("Road") as MeshInstance3D
	var mask: PackedVector2Array = road.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var length: float = main.get("lap_length")
	if wet:
		check(drops!=null, "rain exists")
	var hits := 0
	var last := 0
	for step in 60 * 780:
		if director.phase == RaceDirector.Phase.FINISHED:
			break
		var prev := driver.index
		main.call("_on_frame", driver.drive(car))
		var i := driver.index
		worst = maxi(worst,absi(i-prev))
		var offset := absf((car.global_position-path.positions[i]).dot(path.right(i)))
		var remaining := path.rail(i)-offset-car.spec.width*.5
		if remaining < min_clear:
			min_clear = remaining
			nearest = path.distance_at(i)
		if hits < car.telemetry.wall_hits:
			hits = car.telemetry.wall_hits
			print("CONTACT ",hits," at ",path.distance_at(i)," margin ",remaining)
		if step % 3000 == 2999:
			print("PROGRESS ",def.id," reverse ",rev," step ",step, " m ",path.distance_at(i))
			if i == last:
				break
			last = i
		await physics_frame
		await process_frame
		if harbour and wet and drops!=null:
			var j: int = main.get("_progress_index")
			var survey := length-path.distance_at(j) if rev else path.distance_at(j)
			var open := drops.visible and drops.emitting
			if survey>span[0]+5. and survey<span[1]-5.:
				inside_samples += 1
				if open or not main.get("_sheltered") or mask[j*2].x<.99:
					wet_road += 1
				for coat in car._coats:
					var origin: Vector4 = coat.get_shader_parameter("road_anchor")
					var direction: Vector2 = coat.get_shader_parameter("road_right")
					var right := path.right(j)*(-1. if rev else 1.)
					anchor_error = maxf(anchor_error,absf(origin.w-(survey-span[0])))
					axis_error = maxf(axis_error,direction.distance_to(Vector2(right.x,right.z)))
			elif (survey<span[0]-6. or survey>span[1]+6.) and open:
				visible_rain += 1
	if wet and harbour:
		print("PORTAL reverse ",rev," outside rain ",visible_rain," inside ",inside_samples," leaks ",wet_road,
			" lamp delta m ",anchor_error," axis ",axis_error)
		check(inside_samples>120 and wet_road==0 and visible_rain>120, "underpass did not shelter rain")
		check(not car._coats.is_empty() and anchor_error<.005 and axis_error<.001, "car light phase or direction differs from roof")
	var key := TrackCatalog.run_key(def,rev)
	print("NARROWEST ",key," at ",nearest)
	print("RUN ", key, " ", id, " time ", director.final_ms(), " valid ", director.valid, " splits ", director.splits_ms,
		" hits ", car.telemetry.wall_hits, " resets ", director.resets, " max step ", worst, " min lateral margin ", min_clear)
	check(director.phase == RaceDirector.Phase.FINISHED and director.valid and director.splits_ms.size() == 2, "complete lap")
	check(director.resets == 0 and car.telemetry.wall_hits == 0 and worst <= 2, "contact or discontinuity")
	check(min_clear > 0., "GT sides crossed the surveyed edge on a reference run")
	check(SaveService.best_ms(key, id) > 0 and SaveService.best_ms(key, id) <= director.final_ms(), "saved best")
	main.call("restart_run")
	check(director.next_checkpoint == 0 and director.splits_ms.is_empty() and director.timed_progress() == 0, "restart")
	main.call("set_paused",true)
	var before := director.countdown_left
	for tick in 10:
		await process_frame
	check(director.countdown_left == before, "pause")
	main.call("set_paused",false)
	main.queue_free()
	await process_frame
