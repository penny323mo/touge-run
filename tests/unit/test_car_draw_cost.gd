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
	var a := cars[0].get_node("Visual/Body/RearTrim") as MeshInstance3D
	var b := cars[1].get_node("Visual/Body/RearTrim") as MeshInstance3D
	check(a.mesh == b.mesh, "both GTs share the prebuilt mesh")
	check(a.get_active_material(1) == first and b.get_active_material(1) == second, "the shared GT mesh uses each driver's lamp")
	check(a.get_active_material(0) == b.get_active_material(0), "GT trim reuses a single neutral finish")
	var shell := a.mesh.get_aabb()
	check(shell.position.z < -2.09 and shell.end.z > 1.8 and shell.position.y >= 0.09, "the GT trim spans the lower intake, raised deck and diffuser within road clearance")
	var lenses := a.mesh.surface_get_arrays(1)
	var verts: PackedVector3Array = lenses[Mesh.ARRAY_VERTEX]
	var downturns := Vector2i.ZERO
	for v in verts:
		if absf(v.x) >= 0.60 and v.y < 0.58 and v.z > 1.4:
			downturns[0 if v.x < 0 else 1] += 1
	check(downturns.x >= 2 and downturns.y >= 2, "both ends of the rear light turn down and illuminate on braking")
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
	var card: ShaderMaterial = car.get_node("Visual/ContactShadow").material_override
	car.set_sun_shadow(Vector3.UP, 0.42)
	car.update_sky_reflection(true, 0.1)
	check(is_equal_approx(float(card.get_shader_parameter("open_sky")), 0.5), "cast shadow fades with the coat at a tunnel")
	for coat in car._coats:
		check(is_equal_approx(float(coat.get_shader_parameter("open_sky")), 0.5), "reflection fades at the portal")
	car.update_sky_reflection(true, 0.2)
	check(card.get_shader_parameter("open_sky") == 0.0, "tunnel retains tyre contact only")
	for coat in car._coats:
		check(is_zero_approx(float(coat.get_shader_parameter("open_sky"))), "no outdoor reflection indoors")
	car.update_sky_reflection(false, 0.3)
	for coat in car._coats:
		check(is_equal_approx(float(coat.get_shader_parameter("open_sky")), 1.0), "reflection returns outdoors")
	car.free()


func test_gt_wheel_finish_and_footprint() -> void:
	var h := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	var def := CarCatalog.get_def("gt")
	var spec := CarCatalog.make_spec(def)
	CarVisualBuilder.build_visual(h, spec, CarCatalog.look(def, 0))
	var finishes := {}
	for part: MeshInstance3D in h.get_node("Visual/Wheels/RL").find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var src := part.mesh.surface_get_material(i)
			if src != null:
				finishes[src.resource_name] = part.get_active_material(i)
	var spoke: StandardMaterial3D = finishes.Rim1
	var hub: StandardMaterial3D = finishes.Rim2
	var rubber: StandardMaterial3D = finishes.Tireside
	check(spoke.metallic > 0.5 and rubber.metallic == 0.0 and rubber.roughness > spoke.roughness, "alloy spokes, matte sidewall")
	check(rubber.albedo_color.v < spoke.albedo_color.v and spoke.albedo_color.v < hub.albedo_color.v and hub.albedo_color.v < 0.9, "retain detail from tyre to hub")
	check(spoke.next_pass == null and hub.next_pass == null, "no second wheel draw")
	var card := h.get_node("Visual/ContactShadow") as MeshInstance3D
	var mat := card.material_override as ShaderMaterial
	var radius: Variant = mat.get_shader_parameter("footprint")
	check(radius is Vector2 and is_equal_approx(radius.y * card.mesh.size.y * 0.5, spec.wheel_radius), "shadow falloff follows physical wheel radius")
	h.free()


func test_canopy_and_high_brake_light_follow_only_the_right_car() -> void:
	var sky := CarVisualBuilder.env_sky
	CarVisualBuilder.env_sky = GradientTexture2D.new()
	var cars: Array[ArcadeCar] = []
	var def := CarCatalog.get_def("gt")
	for i in 2:
		var car := ArcadeCar.new()
		car.spec = CarCatalog.make_spec(def)
		car.look = CarCatalog.look(def, 0)
		(Engine.get_main_loop() as SceneTree).root.add_child(car)
		cars.append(car)
	CarVisualBuilder.env_sky = sky
	var player := cars[0]
	var other := cars[1]
	var img := Image.create(4, 4, false, Image.FORMAT_R8)
	img.fill(Color.WHITE)
	var map := ImageTexture.create_from_image(img)
	map.set_meta("coverage", img)
	player.set_canopy(map, Vector3(-1, -1, 0.5))
	player.set_sun_shadow(Vector3.UP, 0.5)
	check(not player._paint.is_empty(), "GT has a clear coat")
	var day := player._paint[0].albedo_color
	var roughness := player._paint[0].roughness
	player._shade_paint(0.2)
	var shaded := player._paint[0].albedo_color
	check(shaded.r < day.r and player._paint[0].roughness > roughness, "tree cover softens the direct glint")
	player._shade_paint(0.2)
	check(shaded == player._paint[0].albedo_color and other._paint[0].albedo_color == day, "no cumulative tint or shared paint")
	player.set_sun_shadow(Vector3.UP, 0.0)
	player._shade_paint(0.2)
	check(player._paint[0].albedo_color == day and is_equal_approx(player._paint[0].roughness, roughness), "changing light restores the original finish")
	var pane := player.get_meta("gt_glass_base") as BaseMaterial3D
	var second_pane := other.get_meta("gt_glass_base") as BaseMaterial3D
	var original := Vector2(pane.metallic, pane.metallic_specular)
	player.set_street(map, Vector4.ONE, true)
	check(is_zero_approx(pane.metallic) and pane.metallic_specular > 0.0 and pane.metallic_specular <= .025,
		"Guia glass keeps the street reflection and a small direct sun highlight")
	check(original == Vector2(second_pane.metallic, second_pane.metallic_specular),
		"a surveyed street does not change the other car's glass")
	player.set_street(map, Vector4.ONE)
	check(original == Vector2(pane.metallic, pane.metallic_specular), "ordinary streets restore the original glass")
	var center := player.get_meta("back_glass") as ShaderMaterial
	var second := other.get_meta("back_glass") as ShaderMaterial
	for braking in [true, false]:
		player.input_frame.brake = 1.0 if braking else 0.0
		player._update_visuals(1.0 / 60.0)
		check(center.get_shader_parameter("stop_light") == braking and not second.get_shader_parameter("stop_light"), "only this driver's third brake light follows the pedal")
	for car in cars:
		car.free()


func _check_coachwork(id: String, car: ArcadeCar, second: ArcadeCar, shell: MeshInstance3D) -> void:
	var other := second.get_node("Visual/Body/Shell") as MeshInstance3D
	var roles := {}
	for i in shell.mesh.get_surface_count():
		var role := shell.mesh.surface_get_material(i).resource_name
		roles[role] = true
		var mat := shell.get_active_material(i) as StandardMaterial3D
		if role == "BodyTrim":
			check(mat.albedo_texture != null and mat.vertex_color_use_as_albedo, id + " fitted trim and number plate")
		if role == "White":
			var another := other.get_active_material(i) as StandardMaterial3D
			check(mat.albedo_color != another.albedo_color, id + " the two selected paints remain independent")
		if role == "Windows":
			var coat := mat.next_pass as ShaderMaterial
			check(coat != null and coat.get_shader_parameter("laminated") == true, id + " has shaped glass reflections")
			check(coat != null and coat.render_priority > mat.render_priority, id + " reflection follows the tinted glass")
	check(shell.mesh.get_surface_count() == 5 and roles.has_all(["LampGlass", "TailRed", "Windows", "BodyTrim", "White"]), id + " five distinct shell surfaces")
	var proxy := car.get_node("Visual/Body/ShadowProxy") as MeshInstance3D
	check(proxy.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and proxy.mesh.get_faces().size() < 2000 * 3, id + " uses a coarse caster")
	check(shell.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, id + " no duplicate shell shadow")
	var box := shell.mesh.get_aabb()
	check(absf(box.size.z - car.spec.length) < 0.25 and absf(box.size.x - car.spec.width) < 0.25, id + " fits the catalog envelope")
	var wheels := car.get_node("Visual/Wheels")
	var radius := float(car.visual_root.get_meta("wheel_radius", 0.0))
	var hubs := ["FL", "RL"] if car.spec.two_wheeler else ["FL", "FR", "RL", "RR"]
	check(wheels.get_child_count() == hubs.size(), id + " independent rolling wheels")
	if CarCatalog.class_id(id) == "classic":
		check(radius > 0.25 and radius < 0.42, id + " existing tyre sizes")
	else:
		near(radius, car.spec.wheel_radius, 0.0001, id + " exact authored tyre size")
	var indices := shell.mesh.get_faces().size()
	var film := car.get_node_or_null("Visual/Body/RaceFilm") as MeshInstance3D
	if id == "tofu":
		check(film == null, "classic hatch keeps its own door lettering")
		check(box.end.y >= 1.31 and box.end.y <= 1.36, "liftback roof keeps its period proportions")
		var labels := car.get_node("Visual/Body").find_children("*", "Label3D", false, false)
		check(labels.size() == 2 and labels[0].text == CarCatalog.TOFU_DOOR_TEXT and labels[1].text == labels[0].text, "both doors carry the original shop name")
		check(labels.size() == 2 and labels[0].position.x * labels[1].position.x < 0.0, "one inscription on each flank")
		var alternate := second.get_node("Visual/Body").find_children("*", "Label3D", false, false)
		check(labels.size() == 2 and alternate.size() == 2 and labels[0].modulate.r < 0.1 and alternate[0].modulate.r > 0.9, "lettering stays readable on white and red")
		var pair := car.get_node_or_null("Visual/Body/Popups") as MeshInstance3D
		check(pair != null, "classic has a pair of working retractable lights")
		if pair:
			indices += pair.mesh.get_faces().size()
			check(pair.mesh.get_surface_count() == 3 and pair.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "both lamps use one three-surface assembly")
			check(pair.rotation.is_zero_approx(), "racing lights start raised")
			var travel := float(pair.get_meta("lower_by", 0.0))
			check(travel < -0.4 and travel > -0.6, "physical travel is limited by the bonnet")
			var raised := [false, false]
			for i in pair.mesh.get_surface_count():
				var role := pair.mesh.surface_get_material(i).resource_name
				var shared := false
				for j in shell.mesh.get_surface_count():
					shared = shared or pair.get_active_material(i) == shell.get_active_material(j)
				check(shared, role + " reuses a shell finish")
				if role != "LampGlass":
					continue
				var lamp := pair.get_active_material(i) as StandardMaterial3D
				check(lamp.emission.r > lamp.emission.b, "warm halogens on the classic")
				var inside := true
				for v: Vector3 in pair.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var exposed := pair.position + v
					var down := pair.position + v.rotated(Vector3.RIGHT, travel)
					if exposed.z < -1.7 and exposed.y > 0.76:
						raised[int(exposed.x > 0.0)] = true
					inside = inside and down.y < 0.645 and down.z > -2.007
				check(inside, "lowered optics stay behind the front sheet metal")
			check(raised[0] and raised[1], "both high rectangular headlamps are up")
	elif car.spec.two_wheeler:
		check(film == null and not CarCatalog.supports_livery(id), "fixed rider suit and graphics")
	else:
		check(film != null, id + " has a race livery on request")
	check(second.get_node_or_null("Visual/Body/RaceFilm") == null, id + " no decal draw on plain paint")
	if film != null:
		indices += film.mesh.get_faces().size()
		check(film.mesh.get_surface_count() == 1 and film.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, id + " single optional draw")
		check(film.get_active_material(0) == shell.get_active_material(0), id + " reuses the trim material")
	car.state.v_fwd = 1.0
	car.state.steer_angle = 0.21
	car._update_visuals(0.02)
	for name: String in hubs:
		var hub := wheels.get_node(name) as Node3D
		var part := hub.get_node("Spin/" + name) as MeshInstance3D
		var expected_z := car.spec.wheelbase * (-0.5 if name.begins_with("F") else 0.5)
		var side := 0.0 if car.spec.two_wheeler else (1.0 if name.ends_with("R") else -1.0)
		check(is_equal_approx(hub.position.z, expected_z) and signf(hub.position.x) == side, id + " " + name + " on the correct axle")
		check(absf(hub.position.y + part.mesh.get_aabb().position.y) < 0.001 and is_equal_approx(hub.position.y, radius), id + " " + name + " sits on the road")
		var shown := 0.08 if car.spec.two_wheeler else 0.21
		check(is_equal_approx(hub.rotation.y, shown if name.begins_with("F") else 0.0), id + " " + name + " steering pivot")
		check(absf((hub.get_node("Spin") as Node3D).rotation.x * radius + 0.02) < 0.0001, id + " rolling distance uses the actual tyre diameter")
		check(part.mesh.get_surface_count() == 2 and part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, id + " " + name + " wheel cost")
		indices += part.mesh.get_faces().size()
	check(indices <= 90000 * 3, id + " complete car triangle budget")


func test_prepared_car_brakes_and_draw_cost() -> void:
	var saved_sky := CarVisualBuilder.env_sky
	CarVisualBuilder.env_sky = GradientTexture2D.new()
	for def: Dictionary in CarCatalog.all():
		if def.id == "gt":
			continue
		var pair: Array[ArcadeCar] = []
		for i in 2:
			var car := ArcadeCar.new()
			car.spec = CarCatalog.make_spec(def)
			car.look = CarCatalog.look(def, i)
			car.look["livery"] = i == 0
			(Engine.get_main_loop() as SceneTree).root.add_child(car)
			pair.append(car)
		var a := pair[0]
		var tail := a.get_meta("tail_material", null) as StandardMaterial3D
		var other := pair[1].get_meta("tail_material", null) as StandardMaterial3D
		var shell := a.get_node("Visual/Body/Shell") as MeshInstance3D
		check(tail != null and other != null and tail != other, def.id + " lamps belong to one car")
		for i in shell.mesh.get_surface_count():
			if shell.mesh.surface_get_material(i).resource_name == "TailRed":
				check(shell.get_active_material(i) == tail, def.id + " all rear lenses follow the brake")
		_check_coachwork(def.id, a, pair[1], shell)
		if tail != null and other != null:
			var rest := tail.emission_energy_multiplier
			a.input_frame.brake = 1.0
			a._update_visuals(1.0 / 60.0)
			check(tail.emission_energy_multiplier > rest and is_equal_approx(other.emission_energy_multiplier, rest), def.id + " only the braking car brightens")
			a.input_frame.brake = 0.0
			a._update_visuals(1.0 / 60.0)
			check(is_equal_approx(tail.emission_energy_multiplier, rest), def.id + " lamps return to rest")
		for car in pair:
			car.free()
	CarVisualBuilder.env_sky = saved_sky
