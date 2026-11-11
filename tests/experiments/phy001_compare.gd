extends SceneTree
## B02 / ADR-PHY-001 experiment: identical scripted inputs on three architectures, same proving ground.
## godot --headless --path . --script tests/experiments/phy001_compare.gd   (TOUGE_EXP_JSON=out.json)

const SPEC_PATH := "res://game/resources/cars/proto_a.tres"
var spec: CarSpec
var world: Node3D
var report: Dictionary = {}


func _initialize() -> void:
	_run()


func _run() -> void:
	spec = load(SPEC_PATH)
	world = Node3D.new()
	root.add_child(world)
	TestGroundBuilder.build(world)
	await physics_frame
	report["engine"] = Engine.get_version_info().string
	report["physics_engine_setting"] = ProjectSettings.get_setting("physics/3d/physics_engine")
	report["physics_server"] = str(PhysicsServer3D)
	report["tick_hz"] = Engine.physics_ticks_per_second
	for kind: String in ["A_character_arcade", "B_rigid_raycast", "C_vehiclebody"]:
		var r := {}
		r["straight"] = await _straight(kind)
		print("  done ", kind, " straight")
		r["brake"] = await _brake(kind)
		print("  done ", kind, " brake")
		r["full_lock_80"] = await _full_lock(kind)
		print("  done ", kind, " full_lock_80")
		r["drift_script"] = await _drift(kind, 60)
		r["drift_script_30hz"] = await _drift(kind, 30)
		r["hill"] = await _hill(kind)
		print("  done ", kind, " hill")
		r["wall"] = await _wall(kind)
		print("  done ", kind, " wall")
		r["perf"] = await _perf(kind)
		print("  done ", kind, " perf")
		var d60: Dictionary = r["drift_script"]
		var d30: Dictionary = r["drift_script_30hz"]
		r["tick_sensitivity_drift_dpos_m"] = snappedf(Vector2(d60.end_x - d30.end_x, d60.end_z - d30.end_z).length(), 0.01)
		report[kind] = r
		print(kind, " ", JSON.stringify(r))
	var out := OS.get_environment("TOUGE_EXP_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	quit()


# ---------- body management ----------
func _spawn(kind: String, pos: Vector3, heading: float) -> Node3D:
	var b: Node3D
	match kind:
		"A_character_arcade":
			var a := ArcadeCar.new()
			a.spec = spec
			b = a
		"B_rigid_raycast":
			var r := RigidCarProto.new()
			r.setup(spec)
			b = r
		"C_vehiclebody":
			var v := VehicleBodyProto.new()
			v.setup(spec)
			b = v
	b.transform = Transform3D(Basis(Vector3.UP, heading + (PI if kind == "C_vehiclebody" else 0.0)), pos + Vector3(0, 0.1, 0))
	world.add_child(b)
	return b


func _fwd(kind: String, b: Node3D) -> Vector3:
	var f := b.global_transform.basis.z if kind == "C_vehiclebody" else -b.global_transform.basis.z
	f.y = 0.0
	return f.normalized()


func _vel(b: Node3D) -> Vector3:
	return (b as RigidBody3D).linear_velocity if b is RigidBody3D else (b as CharacterBody3D).velocity


func _m(kind: String, b: Node3D) -> Dictionary:
	var v := _vel(b)
	var flat := Vector3(v.x, 0, v.z)
	var f := _fwd(kind, b)
	var right := f.cross(Vector3.UP)
	var vf := flat.dot(f)
	var vl := flat.dot(right)
	var yaw := (b as RigidBody3D).angular_velocity.y if b is RigidBody3D else (b as ArcadeCar).state.yaw_rate
	var up := b.global_transform.basis.y
	return {"kmh": flat.length() * 3.6, "slip": rad_to_deg(atan2(-vl, vf)) if flat.length() > 2.0 else 0.0,
		"yaw": yaw, "pos": b.global_position, "tilt_deg": rad_to_deg(up.angle_to(Vector3.UP))}


func _drive(b: Node3D, secs: float, f: VehicleInputFrame, probe: Callable = Callable()) -> void:
	for i in roundi(secs * Engine.physics_ticks_per_second):
		b.call("set_input", f)
		await physics_frame
		if probe.is_valid():
			probe.call()


func _settle(b: Node3D) -> void:
	await _drive(b, 1.0, VehicleInputFrame.new())


static func _f(steer: float, thr: float, brk: float, drift: bool = false) -> VehicleInputFrame:
	return VehicleInputFrame.make(steer, thr, brk, drift)


# ---------- scenarios ----------
const OPEN := Vector3(-60, 0, 225)  # open grass: 460 m ahead (-Z), 180 m to the left before any wall


func _straight(kind: String) -> Dictionary:
	var b := _spawn(kind, OPEN, 0.0)
	await _settle(b)
	var t100 := [-1.0]
	var t := [0.0]
	await _drive(b, 8.0, _f(0, 1, 0), func() -> void:
		t[0] += 1.0 / Engine.physics_ticks_per_second
		if t100[0] < 0 and _m(kind, b).kmh >= 100.0: t100[0] = t[0])
	var m := _m(kind, b)
	b.queue_free()
	await physics_frame
	return {"t_0_100_s": snappedf(t100[0], 0.01), "kmh_after_8s": snappedf(m.kmh, 0.1), "lateral_drift_m": snappedf(absf((m.pos as Vector3).x - OPEN.x), 0.01)}


func _brake(kind: String) -> Dictionary:
	var b := _spawn(kind, OPEN, 0.0)
	await _settle(b)
	await _drive(b, 6.0, _f(0, 1, 0))
	var v0: float = _m(kind, b).kmh
	var p0: Vector3 = b.global_position
	var stop := [-1.0]
	var t := [0.0]
	var max_tilt := [0.0]
	await _drive(b, 6.0, _f(0, 0, 1), func() -> void:
		t[0] += 1.0 / Engine.physics_ticks_per_second
		var m := _m(kind, b)
		max_tilt[0] = maxf(max_tilt[0], m.tilt_deg)
		if stop[0] < 0 and m.kmh < 1.0: stop[0] = t[0])
	var d := _flat_dist(p0, b.global_position)
	b.queue_free()
	await physics_frame
	return {"from_kmh": snappedf(v0, 0.1), "stop_time_s": snappedf(stop[0], 0.01), "dist_6s_m": snappedf(d, 0.1), "max_pitch_tilt_deg": snappedf(max_tilt[0], 0.1)}


func _full_lock(kind: String) -> Dictionary:
	var b := _spawn(kind, OPEN, 0.0)
	await _settle(b)
	await _drive_to_speed(kind, b, 80.0)
	var max_slip := [0.0]
	var max_yaw := [0.0]
	var max_tilt := [0.0]
	await _drive(b, 5.0, _f(-1, 0.4, 0), func() -> void:
		var m := _m(kind, b)
		max_slip[0] = maxf(max_slip[0], absf(m.slip))
		max_yaw[0] = maxf(max_yaw[0], absf(m.yaw))
		max_tilt[0] = maxf(max_tilt[0], m.tilt_deg))
	var m := _m(kind, b)
	b.queue_free()
	await physics_frame
	return {"max_slip_deg": snappedf(max_slip[0], 0.1), "max_yaw": snappedf(max_yaw[0], 0.01), "max_roll_tilt_deg": snappedf(max_tilt[0], 0.1), "end_kmh": snappedf(m.kmh, 0.1), "spun": max_slip[0] > 90.0, "rolled_over": max_tilt[0] > 60.0}


func _drift(kind: String, hz: int) -> Dictionary:
	Engine.physics_ticks_per_second = hz
	var b := _spawn(kind, OPEN, 0.0)
	await _settle(b)
	await _drive_to_speed(kind, b, 80.0)
	var max_slip := [0.0]
	var max_yaw := [0.0]
	var max_tilt := [0.0]
	var probe := func() -> void:
		var m := _m(kind, b)
		max_slip[0] = maxf(max_slip[0], absf(m.slip))
		max_yaw[0] = maxf(max_yaw[0], absf(m.yaw))
		max_tilt[0] = maxf(max_tilt[0], m.tilt_deg)
	var p0: Vector3 = b.global_position
	await _drive(b, 0.4, _f(-1, 1, 0, true), probe)
	await _drive(b, 2.0, _f(-0.6, 1, 0), probe)
	var slip_mid: float = absf(_m(kind, b).slip)
	await _drive(b, 1.0, _f(0.6, 0.5, 0), probe)
	await _drive(b, 2.5, _f(0, 0.5, 0), probe)
	var m := _m(kind, b)
	b.queue_free()
	await physics_frame
	Engine.physics_ticks_per_second = 60
	return {"max_slip_deg": snappedf(max_slip[0], 0.1), "slip_after_hold_deg": snappedf(slip_mid, 0.1), "end_slip_deg": snappedf(m.slip, 0.1),
		"end_kmh": snappedf(m.kmh, 0.1), "max_yaw": snappedf(max_yaw[0], 0.01), "recovered": absf(m.slip) < 5.0 and max_slip[0] < 90.0,
		"spun": max_slip[0] > 90.0, "rolled_over": max_tilt[0] > 60.0,
		"end_x": (m.pos as Vector3).x - p0.x, "end_z": (m.pos as Vector3).z - p0.z}


func _hill(kind: String) -> Dictionary:
	var b := _spawn(kind, Vector3(80, 0, -80), PI)
	await _settle(b)
	var max_y := [-99.0]
	var min_y := [99.0]
	var air := [0]
	var max_tilt := [0.0]
	await _drive(b, 9.0, _f(0, 0.8, 0), func() -> void:
		var y := b.global_position.y
		max_y[0] = maxf(max_y[0], y)
		min_y[0] = minf(min_y[0], y)
		max_tilt[0] = maxf(max_tilt[0], _m(kind, b).tilt_deg)
		if _airborne(b): air[0] += 1)
	var m := _m(kind, b)
	b.queue_free()
	await physics_frame
	return {"crossed": (m.pos as Vector3).z > 50.0, "end_kmh": snappedf(m.kmh, 0.1), "max_y": snappedf(max_y[0], 0.01), "min_y": snappedf(min_y[0], 0.01), "airborne_frames": air[0], "max_tilt_deg": snappedf(max_tilt[0], 0.1)}


func _wall(kind: String) -> Dictionary:
	var b := _spawn(kind, Vector3(10, 0, 0), PI * 0.5)
	await _settle(b)
	var min_x := [999.0]
	var max_y := [-99.0]
	var max_tilt := [0.0]
	await _drive(b, 4.0, _f(0, 1, 0), func() -> void:
		min_x[0] = minf(min_x[0], b.global_position.x)
		max_y[0] = maxf(max_y[0], b.global_position.y)
		max_tilt[0] = maxf(max_tilt[0], _m(kind, b).tilt_deg))
	var x0 := b.global_position.x
	await _drive(b, 3.0, _f(0, 0, 1))
	var escaped := b.global_position.x - x0
	b.queue_free()
	await physics_frame
	return {"min_x": snappedf(min_x[0], 0.01), "tunnelled": min_x[0] < -9.5, "max_y": snappedf(max_y[0], 0.01), "max_tilt_deg": snappedf(max_tilt[0], 0.1), "reverse_escape_m": snappedf(escaped, 0.1)}


func _perf(kind: String) -> Dictionary:
	var b := _spawn(kind, OPEN, 0.0)
	await _settle(b)
	var acc := [0.0, 0]
	var usec0 := Time.get_ticks_usec()
	await _drive(b, 5.0, _f(-0.5, 1, 0), func() -> void:
		acc[0] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		acc[1] += 1)
	var wall := (Time.get_ticks_usec() - usec0) / 1000.0
	b.queue_free()
	await physics_frame
	return {"avg_physics_process_ms": snappedf(float(acc[0]) / maxi(int(acc[1]), 1) * 1000.0, 0.001), "frames": acc[1], "wall_ms_total": snappedf(wall, 0.1)}


# ---------- helpers ----------
func _drive_to_speed(kind: String, b: Node3D, kmh: float) -> void:
	for i in 60 * 15:
		if _m(kind, b).kmh >= kmh:
			return
		b.call("set_input", _f(0, 1, 0))
		await physics_frame


func _airborne(b: Node3D) -> bool:
	if b is CharacterBody3D:
		return not (b as CharacterBody3D).is_on_floor()
	if b is VehicleBody3D:
		for c in b.get_children():
			if c is VehicleWheel3D and (c as VehicleWheel3D).is_in_contact():
				return false
		return true
	# rigid proto: ray down from centre
	var q := PhysicsRayQueryParameters3D.create(b.global_position + Vector3.UP, b.global_position + Vector3.DOWN * 0.6)
	q.exclude = [(b as CollisionObject3D).get_rid()]
	return b.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


static func _flat_dist(a: Vector3, c: Vector3) -> float:
	return Vector2(a.x - c.x, a.z - c.z).length()
