extends SceneTree
## The hotel uses a dedicated material. Inspect a live Track in both directions
## so a missing mesh, a renamed item or a shared uniform fails the same test.
var failures := 0


func _initialize() -> void:
	if OS.get_environment("GUIA_TEST_PROFILE") != "isolated":
		quit(2)
		return
	call_deferred("_exercise")


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		print("FAIL ",description)


func _exercise() -> void:
	GameConfig.track_id = "TRK-15"
	GameConfig.car_id = "gt"
	GameConfig.set_mode_index(0)
	var library := load(GuiaScenery.PREFIX+"landmarks.res") as MeshLibrary
	for dark in [false,true]:
		GameConfig.time_of_day = "night" if dark else "day"
		GameConfig.reverse = dark
		var scene: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
		root.add_child(scene)
		await physics_frame
		var track := scene.get_node("Track")
		var count := 0
		var matched := 0
		for id in library.get_item_list():
			var mesh := library.get_item_mesh(id)
			var hotel := library.get_item_name(id) == "president-hotel"
			if hotel:
				count += 1
				_expect(mesh.get_aabb().has_point(Vector3(-494.,15.,-312.)), "renamed hotel geometry")
			for node in track.get_children():
				if not node is MeshInstance3D or node.mesh != mesh:
					continue
				matched += 1
				var mat := node.material_override as ShaderMaterial
				_expect(mat != null, "missing landmark shader")
				if mat != null:
					_expect(mat.get_shader_parameter("landmark")==true, "missing landmark flag")
					_expect((mat.get_shader_parameter("presidente")==true)==hotel, "hotel flag on wrong mesh")
					_expect(mat.get_shader_parameter("night")==dark, "time of day lost on duplicate")
		_expect(count==1 and matched==library.get_item_list().size(), "expected one hotel among the installed landmarks")
		print("Hotel ",GameConfig.time_of_day," reverse ",dark," matches ",matched," named ",count)
		scene.queue_free()
		await process_frame
	print("Guia hotel failures ",failures)
	quit(1 if failures else 0)
