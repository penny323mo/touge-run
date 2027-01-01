extends TestCase
## Check loaded meshes and their real transforms. Rendered view and full-lap
## measurements are separate from these local road-plane checks.

const Trim := preload("res://game/scripts/physics/concept_trim.gd")


func _car(id: String) -> ArcadeCar:
	var def := CarCatalog.get_def(id)
	var car := ArcadeCar.new()
	car.spec = CarCatalog.make_spec(def)
	car.look = CarCatalog.look(def, 0)
	car.look.livery = true
	(Engine.get_main_loop() as SceneTree).root.add_child(car)
	car.set_physics_process(false)
	return car


func _lowest(root: Node3D, part: MeshInstance3D) -> float:
	var transform := root.global_transform.affine_inverse() * part.global_transform
	var bottom := INF
	for surface in part.mesh.get_surface_count():
		var points: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for point in points:
			bottom = minf(bottom, (transform * point).y)
	return bottom


func test_fleet_digits() -> void:
	var patterns := {}
	var number := 0
	for def: Dictionary in CarCatalog.all():
		number += 1
		check(Trim.FLEET.get(def.body, 1) == number, def.id + " assigned to its own TR number")
		var plate := Trim._plate_image(number)
		var pair := []
		for x: int in [64, 81]:
			var rows := PackedInt32Array()
			for y in 7:
				var row := 0
				for j in 5:
					row = row * 2 + int(plate.get_pixel(x + 1 + 3 * j, 4 + y * 3).r < 0.5)
				rows.append(row)
			pair.append(rows)
		if number > 9:
			check(pair[0] == PackedInt32Array([4, 12, 20, 4, 4, 4, 31]), "tens digit of " + str(number))
		if number == 9:
			check(pair[1] == PackedInt32Array([14, 17, 17, 15, 1, 2, 28]), "TR-09 includes a nine")
		check(not patterns.has(str(pair)), "number plate is unique for " + def.id)
		patterns[str(pair)] = true
	check(number == 16, "all player plates covered")


func test_body_clearance_under_combined_braking_and_roll() -> void:
	for id: String in ["gt", "sprint", "roadster", "apex", "vector", "kart", "formula", "grandprix"]:
		var car := _car(id)
		var low := INF
		car.state.v_fwd = 23.0
		for turn: float in [-1.25, 1.25]:
			car.state.yaw_rate = turn
			for brake: float in [0.0, 1.0]:
				car.input_frame.brake = brake
				car.input_frame.throttle = 1.0 - brake
				car._update_visuals(2.0)
				var paths := ["Model/BodyMerged", "RearTrim"] if id == "gt" else ["Shell", "RaceFilm"]
				for name: String in paths:
					var part := car.visual_root.get_node("Body/" + name) as MeshInstance3D
					var clearance := _lowest(car.visual_root, part)
					if id == "gt":
						check(clearance > 0.030, "GT %s under turning and braking has %.2f mm" % [name, 1000.0 * clearance])
					low = minf(low, clearance)
		check(low > 0.030, "%s has %.2f mm under the splitter and graphics" % [id, 1000.0 * low])
		note("%s moving body minimum %.2f mm" % [id, 1000.0 * low])
		car.free()


func test_bike_lean_contact_and_recovery() -> void:
	var car := _car("moto")
	var visual := car.visual_root
	var body := visual.get_node("Body") as Node3D
	var wheels := visual.get_node("Wheels") as Node3D
	var card := visual.get_node("ContactShadow") as Node3D
	var shadow := card.transform
	var shell := body.get_node("Shell") as MeshInstance3D
	var minimum := INF
	var maximum := -INF
	check(not car.has_node("GroundCapsuleL") and not car.has_node("GroundCapsuleR"), "no side capsules")
	for axle: String in ["F", "R"]:
		var contact := car.get_node("GroundWheel" + axle) as CollisionShape3D
		var hub := wheels.get_node(axle + "L") as Node3D
		check(contact.position.is_equal_approx(hub.position), "collision centre on the " + axle + " axle")
		near((contact.shape as SphereShape3D).radius, 0.308, 0.0001, "contact radius")
	car.state.v_fwd = 14.0
	car.input_frame.brake = 1.0
	for up: Vector3 in [Vector3.UP, Vector3(0.05, 1.0, 0.16).normalized()]:
		visual.basis = ArcadeCar._basis_for(0.8, up)
		for fraction: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			car.state.lean_angle = car.spec.lean_limit * fraction
			car.state.steer_angle = car.spec.steering_limit * signf(fraction)
			car._update_visuals(1.0 / 60.0)
			check(body.transform.is_equal_approx(wheels.transform), "rider and wheels lean together")
			near(body.rotation.z, car.state.lean_angle, 0.0001, "both directions follow state lean")
			check(card.transform == shadow, "shadow stays on road")
			check(_lowest(visual, shell) > 0.03, "fairing and rider stay clear")
			for name: String in ["FL", "RL"]:
				var part := wheels.get_node(name + "/Spin/" + name) as MeshInstance3D
				var low := _lowest(visual, part)
				minimum = minf(minimum, low)
				maximum = maxf(maximum, low)
				near(low, 0.0, 0.0015, "banked " + name + " tyre on the road")
	note("both banked tyres, %.3f to %.3f mm" % [minimum * 1000.0, maximum * 1000.0])
	car.reset_to_spawn()
	check(body.transform.is_equal_approx(Transform3D.IDENTITY) and wheels.transform.is_equal_approx(Transform3D.IDENTITY), "recovery leaves the rider upright")
	check((wheels.get_node("FL") as Node3D).rotation.is_zero_approx(), "recovery centres the front fork")
	car.free()


func test_moto_single_spray_and_contact_patch() -> void:
	for id: String in ["moto", "grandprix", "coupe"]:
		var car := _car(id)
		var fx := CarFx.new()
		fx.wet_surface = true
		car.add_child(fx)
		fx.set_process(false)
		var tyres := 1 if car.spec.two_wheeler else 2
		check(fx._trails.size() == tyres and fx._spray.size() == tyres, id + " one wet wake and strip per rear tyre")
		check(fx._smoke.size() == 2 * tyres and fx._puff.size() == 2 * tyres, id + " one emitter set per wheel")
		car.telemetry.on_ground = true
		car.telemetry.speed_kmh = 95.0
		car.state.v_fwd = 95.0 / 3.6
		fx._process(1.0 / 60.0)
		for sp in fx._spray:
			check(sp.emitting, "wet wake enabled at speed")
		fx._lay_marks(1.0)
		car.position.z -= 1.0
		fx._lay_marks(1.0)
		for i in tyres:
			var strip := fx._trails[i]
			var p: Dictionary = strip.points.back()
			var pos := (Vector3(p.l) + Vector3(p.r)) * 0.5
			var sp := fx._spray[i]
			near(sp.position.x, pos.x, 0.0001, "water and rubber come from same contact")
			near(pos.z, car.position.z + car.spec.wheelbase * 0.5, 0.0001, "rear axle")
			if car.spec.two_wheeler:
				near(pos.x, 0.0, 0.0001, "bike sprays from the one central tyre")
				near(sp.direction.x, 0.0, 0.0001, "no lateral jet")
				near(Vector3(p.l).distance_to(p.r), 0.15, 0.0001, "bike tread width")
			else:
				check(pos.x * (-1.0 if i == 0 else 1.0) > 0.4, "four-wheel side preserved")
		car.wall_hit.emit(4.0)
		check(fx._sparks.amount > 0, "spark emitter armed")
		if car.spec.two_wheeler:
			check(fx._sparks.position.y <= 0.321, "sparks stay below the rider")
		car.free()


func test_single_seat_camera_clearance_and_horizon() -> void:
	for id: String in ["kart", "moto", "formula", "grandprix"]:
		var car := _car(id)
		var camera := ChaseCamera.new()
		camera.target = car
		camera.near = 0.1
		(Engine.get_main_loop() as SceneTree).root.add_child(camera)
		camera.set_physics_process(false)
		var clearance := INF
		for d in [0, 10]:
			for h in [0, 10]:
				for a in [0, 10]:
					camera.set_framing(Vector3i(d, h, a), false)
					var arm := camera.chase_arm()
					var rear := atan2(arm.y - 0.05, arm.x - car.spec.length * 0.5)
					var pitch := atan2(arm.y - 0.75, arm.x + camera.look_ahead)
					clearance = minf(clearance, camera.chase_fov(0.0) * 0.5 - rad_to_deg(rear - pitch))
		check(clearance > 1.4, id + " wing or tyre meets the framing margin")
		near(camera.near, 0.205 if id == "moto" else 0.1, 0.0001, "clip plane")
		if id == "moto":
			camera.hood = true
			for turn: float in [-1.0, 1.0]:
				car.state.lean_angle = car.spec.lean_limit * turn
				car._update_visuals(0.02)
				camera.preview()
				check(camera.global_position.x * turn < -0.7, "camera follows the helmet")
				check(absf(camera.global_basis.x.y) < 0.10, "rider horizon rolls under 6 degrees")
				camera.steady = true
				camera.preview()
				near(camera.global_basis.x.y, 0.0, 0.0002, "steady mode horizon")
				camera.steady = false
		camera.free()
		car.free()
