extends SceneTree
## Check the installed draw layers, not just the offline mesh names. One
## covered stand sits behind the wall. The grid crowd and apron stay lit.
const SHELTERED := 1 << 2
var failures := 0


func _initialize() -> void:
	if OS.get_environment("GUIA_TEST_PROFILE") != "isolated":
		quit(2)
		return
	call_deferred("_exercise")


func _expect(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ",what)


func _fixtures(mesh: Mesh) -> void:
	var by_bay := PackedInt32Array()
	by_bay.resize(12)
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in indices:
			if absf(colours[i].a - .552) > .004:
				continue
			var point := points[i]
			var bay := roundi((point.x + 639.5) / 7.0)
			var delta := point - Vector3(-639.5+7.0*bay,13.128,-281.79)
			_expect(bay >= 0 and bay < by_bay.size() and absf(delta.x) < .84 and absf(delta.z) < .12 and absf(delta.y) < .01, "lamp moved away from canopy")
			_expect(normals[i].y < -.99, "fixture faces away from seats")
			if bay >= 0 and bay < by_bay.size():
				by_bay[bay] += 1
	for count in by_bay:
		_expect(count == 6, "expected two emitter triangles per bay")
	print("Downlights ",by_bay)


func _exercise() -> void:
	GameConfig.track_id = "TRK-15"
	GameConfig.car_id = "gt"
	GameConfig.set_mode_index(0)
	var district := load(GuiaScenery.PREFIX+"district.res") as MeshLibrary
	var tier: Mesh
	var overhead := {}
	for id in district.get_item_list():
		var name := district.get_item_name(id)
		if name in ["GuiaStand6", "GuiaCrossing0", "GuiaCrossing1", "GuiaCrossing2", "GuiaCrossing3",
				"GuiaOceanus1", "GuiaOceanus2", "GuiaOceanus3", "GuiaOceanus4", "GuiaOceanus5"]:
			overhead[district.get_item_mesh(id)] = name
		if name == "LisboaTier":
			_expect(tier == null, "duplicate upper tier")
			tier = district.get_item_mesh(id)
	_expect(tier != null, "missing baked tier")
	if tier != null:
		_fixtures(tier)
	for dark in [false,true]:
		GameConfig.time_of_day = "night" if dark else "day"
		GameConfig.reverse = dark
		var scene: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
		root.add_child(scene)
		# Physics signals still fire while the track is paused for shader
		# warm-up. Night and dusk need extra draws for the two moving lights.
		for j in 180:
			if not paused:
				break
			await process_frame
		if paused:
			push_error("Track remained in lighting warm-up")
			quit(2)
			return
		for j in 8:
			await physics_frame
		var track := scene.get_node("Track")
		var warm: Array = track.get_meta("survey_warm", [])
		var crowns := track.get_node("GuiaHill")
		var primed := 0
		for cell: GeometryInstance3D in warm:
			if cell.get_parent() != crowns:
				continue
			primed += 1
			var forest := cell as MultiMeshInstance3D
			_expect(forest != null and forest.multimesh.instance_count > 0, "empty canopy warm-up")
			if forest != null:
				var radius := forest.multimesh.custom_aabb.size.length() * .5
				_expect(forest.visibility_range_end == ceilf(Grove.LAST_TIP + radius + forest.visibility_range_end_margin),
					"canopy range was not restored before countdown")
		_expect(primed == 1, "expected one real Guia canopy cell during warm-up")
		var covered := 0
		var open := 0
		var elevated := 0
		var crossings := {}
		for node in track.get_children():
			if not node is GeometryInstance3D:
				continue
			var masked: bool = (node.layers & SHELTERED) != 0
			if node is MeshInstance3D and node.mesh == tier:
				elevated += 1
				_expect(node.layers == SHELTERED, "upper tier exposed to headlamp")
				continue
			if node is MeshInstance3D and overhead.has(node.mesh):
				var part: String = overhead[node.mesh]
				_expect(not crossings.has(part) and node.layers == SHELTERED, "duplicate or exposed "+part)
				crossings[part] = true
				continue
			var mat := node.material_override as ShaderMaterial
			if node is MultiMeshInstance3D and mat != null and mat.shader != null and mat.shader.resource_path.ends_with("guia_paddock.gdshader") and mat.get_shader_parameter("crowd") == true:
				var seated: bool = mat.get_shader_parameter("lisboa_tier") == true
				_expect(mat.get_shader_parameter("night") == dark, "crowd ignored time of day")
				var mm: MultiMesh = node.multimesh
				if seated:
					covered += 1
					_expect(node.layers == SHELTERED and mm.instance_count > 800, "exposed or empty seats")
					# The dummy headless renderer returns an identity transform.
					if DisplayServer.get_name() == "headless":
						continue
					for i in mm.instance_count:
						var pos := mm.get_instance_transform(i).origin
						if i == 0: print("Checking ",mm.instance_count," seats on ",DisplayServer.get_name())
						_expect(pos.x > -643 and pos.x < -559 and pos.y > 5 and pos.y < 11 and pos.z > -287 and pos.z < -278, "uncovered spectator in sheltered batch")
					continue
				open += 1
				_expect((node.layers & 1) != 0, "grid crowd lost direct illumination")
			_expect(not masked, "unexpected geometry in sheltered layer")
		_expect(crossings.size() == 10, "incomplete set of high structures")
		_expect(elevated == 1 and covered == 1 and open > 0, "expected one protected stand and open grid spectators")
		var beam := scene.get("_headlight") as SpotLight3D
		if dark:
			_expect(beam != null, "missing headlamp")
			if beam != null:
				_expect(beam.light_cull_mask & SHELTERED == 0 and beam.light_cull_mask & 1 != 0, "lamp sees covered tier or misses roadway")
				_expect(is_equal_approx(beam.spot_range,88.) and is_equal_approx(beam.spot_angle,43.) and is_equal_approx(beam.light_energy,16.), "lamp reach, angle or output changed")
		print("Tier ",GameConfig.time_of_day," reverse ",dark," static ",elevated," seated ",covered," grid ",open)
		scene.queue_free()
		for j in 8:
			await process_frame
		# The dummy audio mixer runs on real time even with --fixed-fps.
		# Drain the voices and let AudioServer remove retained playbacks.
		if DisplayServer.get_name() != "headless":
			OS.delay_msec(180)
			for j in 6:
				await process_frame
	print("Guia tier failures ",failures)
	quit(1 if failures else 0)
