extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	var main: Node3D = (load("res://game/scenes/boot/proving_ground.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	car.reset_to_spawn(Transform3D(Basis(Vector3.UP, PI), Vector3(80, 0.05, -80)))
	for i in 540:
		car.set_input(VehicleInputFrame.make(0, 0.8, 0))
		await physics_frame
		if not car.is_on_floor() or i % 30 == 0:
			print("%3d z=%6.2f y=%5.2f floor=%s n=%s vfwd=%5.2f vel=%s" % [i, car.global_position.z, car.global_position.y, car.is_on_floor(), car.get_floor_normal().snappedf(0.01), car.state.v_fwd, car.velocity.snappedf(0.01)])
	quit()
