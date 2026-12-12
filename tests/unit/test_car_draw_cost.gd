extends TestCase
## Draw cost of the cars (2026-11-23): the CONCEPT GT body is one pre-merged mesh
## (tools/merge_concept_body.gd), its ~36 parts no longer drawn one by one; the wheels still turn on
## their own, and the brake lights still drive the merged body's lamp surface.


func _drawn(n: Node) -> int:
	var c := 0
	for x in n.find_children("*", "GeometryInstance3D", true, false):
		var g := x as GeometryInstance3D
		var shown := true
		var cur: Node = g
		while cur != null and cur != n:
			if cur is Node3D and not (cur as Node3D).visible:
				shown = false
			cur = cur.get_parent()
		if shown:
			c += 1
	return c


func test_concept_body_is_one_mesh() -> void:
	var h := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	var def := CarCatalog.get_def("gt")
	CarVisualBuilder.build_visual(h, CarCatalog.make_spec(def), CarCatalog.look(def, 0))
	var merged := h.find_child("BodyMerged", true, false) as MeshInstance3D
	check(merged != null and merged.mesh.get_surface_count() <= 12, "the body is one mesh with a surface per material")
	var n := _drawn(h)
	check(n <= 32, "the whole car draws %d instances (was 63 before the merge)" % n)
	check(h.find_child("Wheels", true, false).get_child_count() == 4, "four wheels of its own")
	var tail: Variant = h.get_meta("tail_material", null)
	var lit := false
	for s in merged.mesh.get_surface_count():
		lit = lit or merged.get_active_material(s) == tail
	check(lit, "the brake lights light the merged body's lamps")
	var trim := h.get_node("Visual/Body/RearTrim") as MeshInstance3D
	check(trim.mesh.get_surface_count() == 2 and trim.get_active_material(1) == tail, "trim and brake lenses move with the body and share its lamp")
	check(trim.mesh.get_faces().size() <= 1200 * 3 and trim.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "rear detail stays within the mobile triangle and shadow budget")
	h.free()


func test_concept_lamps_are_per_car() -> void:
	var cars: Array[ArcadeCar] = []
	var def := CarCatalog.get_def("gt")
	for i in 2:
		var car := ArcadeCar.new()
		car.spec = CarCatalog.make_spec(def)
		car.look = CarCatalog.look(def, i)
		(Engine.get_main_loop() as SceneTree).root.add_child(car)
		cars.append(car)
	var first := cars[0].get_meta("tail_material") as StandardMaterial3D
	var second := cars[1].get_meta("tail_material") as StandardMaterial3D
	var rest := first.emission_energy_multiplier
	cars[0].input_frame.brake = 1.0
	cars[0]._update_visuals(1.0 / 60.0)
	check(first.emission_energy_multiplier > rest and is_equal_approx(second.emission_energy_multiplier, rest), "only the braking car brightens")
	cars[0].input_frame.brake = 0.0
	cars[0]._update_visuals(1.0 / 60.0)
	check(is_equal_approx(first.emission_energy_multiplier, rest), "release restores the running lights")
	for car in cars:
		car.free()


func test_tunnel_fades_only_the_outdoor_coat() -> void:
	var saved_sky := CarVisualBuilder.env_sky
	CarVisualBuilder.env_sky = GradientTexture2D.new()
	var car := ArcadeCar.new()
	var def := CarCatalog.get_def("gt")
	car.spec = CarCatalog.make_spec(def)
	car.look = CarCatalog.look(def, 0)
	(Engine.get_main_loop() as SceneTree).root.add_child(car)
	CarVisualBuilder.env_sky = saved_sky
	check(car._coats.size() >= 2, "paint and glass have separate reflection passes")
	car.update_sky_reflection(true, 0.1)
	for coat in car._coats:
		check(is_equal_approx(float(coat.get_shader_parameter("open_sky")), 0.5), "reflection fades at the portal")
	car.update_sky_reflection(true, 0.2)
	for coat in car._coats:
		check(is_zero_approx(float(coat.get_shader_parameter("open_sky"))), "no outdoor reflection indoors")
	car.update_sky_reflection(false, 0.3)
	for coat in car._coats:
		check(is_equal_approx(float(coat.get_shader_parameter("open_sky")), 1.0), "reflection returns outdoors")
	car.free()
