extends TestCase
## Check what actually gets drawn, including the four wheel material overrides.


func test_commuter_cost_motion_shade_and_lights_are_per_car() -> void:
	var seen: Array[ShaderMaterial] = []
	for id: String in ["traffic_a", "traffic_b", "liftback", "traffic_a"]:
		var body := TrafficBody.new()
		var spec := CarCatalog.make_spec(CarCatalog.get_def("tofu"))
		body.prepare(spec, {"body": id, "paint": Traffic.PAINTS[seen.size()]})
		check(body.rear_patch.x > 0.5 and body.rear_patch.z > 0.7, id + " rear patch comes from the back axle")
		var mesh := body.get_node("Visual/Body/Shell") as MeshInstance3D
		var cast := body.get_node("Visual/Body/ShadowProxy") as MeshInstance3D
		var visible := [mesh]
		check(body.spin_nodes.size() == 4, id + " four rotating wheels")
		for node in body.spin_nodes:
			visible.append(node.get_child(0))
		var tris := 0
		for part: MeshInstance3D in visible:
			check(part.mesh.get_surface_count() == 1 and part.get_active_material(0) == body.finish, id + " single instance material on " + str(part.name))
			tris += part.mesh.get_faces().size() / 3
		var proxy := cast.mesh.get_faces().size() / 3
		check(tris > 0 and tris <= 6500 and proxy > 0 and proxy <= 800, id + " geometry budget")
		check(not seen.has(body.finish), id + " light state never shared between cars")
		seen.append(body.finish)
		body.set_sun(Vector3.UP, 0.45, false)
		body.present(0.1, 14.0, true, true, false, null, 40.0, 0.0)
		check(absf(body.spin_nodes[0].rotation.x) > 0.1, "a rolling tyre")
		near(body.finish.get_shader_parameter("stop_light"), 1.0, 0.01, "braking")
		body.present(0.5, 12.0, false, true, true, null, 45.0, 0.0)
		near(body.finish.get_shader_parameter("stop_light"), 0.0, 0.01, "no stop lamp when coasting")
		body._set_shade(0.85)
		body.set_sun(Vector3.UP, 0.0, false)
		near(body.finish.get_shader_parameter("lamps"), 1.0, 0.01, "changing quality keeps tunnel lamps")
		near(body.finish.get_shader_parameter("sun_cover"), 0.0, 0.01, "no double shadow after changing quality")
		body.reset_lights()
		near(body.finish.get_shader_parameter("lamps"), 0.0, 0.01, "restart in daylight")
		near(body.spin_nodes[0].rotation.x, 0.0, 0.01, "restart wheel position")
		note("%s %d visible, %d caster, %d material draws" % [id, tris, proxy, visible.size()])
		body.free()


func test_quality_switch_clears_player_shade_on_realtime_shadows() -> void:
	var car := ArcadeCar.new()
	var card := ShaderMaterial.new()
	card.shader = load("res://game/assets/shaders/blob_shadow.gdshader")
	car._contact = card
	var coat := ShaderMaterial.new()
	coat.shader = load("res://game/assets/shaders/car_coat.gdshader")
	car._coats.append(coat)
	car.set_sun_shadow(Vector3.UP, 0.44)
	car.sun_cover = 1.0
	car._shade_paint(0.2)
	near(coat.get_shader_parameter("sun_cover"), 1.0, 0.01, "in deep shade")
	car.set_sun_shadow(Vector3.UP, 0.0)
	near(coat.get_shader_parameter("sun_cover"), 0.0, 0.001, "clear the paint")
	near(card.get_shader_parameter("car_cover"), 0.0, 0.001, "clear the shadow card")
	car.set_sun_shadow(Vector3.UP, 0.44)
	car._shade_paint(0.2)
	near(coat.get_shader_parameter("sun_cover"), 0.0, 0.001, "no cached shade in a sunny spot")
	car.free()
