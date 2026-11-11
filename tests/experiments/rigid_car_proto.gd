class_name RigidCarProto
extends RigidBody3D
## ADR-PHY-001 candidate B: RigidBody3D + 4 raycast suspension springs + custom linear tire model.
## Experiment-only prototype (not production code). Same CarSpec numbers where they map.

var spec: CarSpec
var input_frame: VehicleInputFrame = VehicleInputFrame.new()
var steer_angle: float = 0.0
const REST := 0.45
const K := 38000.0          # N/m per wheel
const DAMP := 3800.0        # N·s/m per wheel
const C_LAT := 9000.0       # N per m/s lateral slip
const MU := 1.05
const HANDBRAKE_REAR_MU := 0.45
var _wheels: Array[Vector3] = []


func setup(p_spec: CarSpec) -> void:
	spec = p_spec
	mass = spec.mass_estimate
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.35, 0)
	can_sleep = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(spec.width, 0.5, spec.length)
	cs.shape = box
	cs.position = Vector3(0, 0.75, 0)
	add_child(cs)
	var hx := spec.width * 0.5 - 0.15
	var hz := spec.wheelbase * 0.5
	_wheels = [Vector3(-hx, 0.6, -hz), Vector3(hx, 0.6, -hz), Vector3(-hx, 0.6, hz), Vector3(hx, 0.6, hz)]


func set_input(f: VehicleInputFrame) -> void:
	input_frame = f


func _physics_process(dt: float) -> void:
	var b := global_transform.basis
	var fwd_speed := linear_velocity.dot(-b.z)
	var ratio := clampf(absf(fwd_speed) / spec.max_speed, 0.0, 1.0)
	var limit := lerpf(spec.steering_limit, spec.steering_limit_high_speed, ratio)
	steer_angle = move_toward(steer_angle, -input_frame.steer * limit, spec.steering_response * dt)
	var space := get_world_3d().direct_space_state
	for i in 4:
		var local: Vector3 = _wheels[i]
		var origin := global_transform * local
		var down := -b.y
		var q := PhysicsRayQueryParameters3D.create(origin, origin + down * (REST + spec.wheel_radius))
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var dist: float = origin.distance_to(hit.position)
		var comp := REST + spec.wheel_radius - dist
		var r: Vector3 = hit.position - global_position
		var pv := linear_velocity + angular_velocity.cross(r)
		var up := b.y
		var load := maxf(K * comp - DAMP * pv.dot(up), 0.0)
		apply_force(up * load, r)
		var front := i < 2
		var wfwd := -b.z
		if front:
			wfwd = wfwd.rotated(up, steer_angle)
		var wlat := wfwd.cross(up).normalized()
		var lat_v := pv.dot(wlat)
		var mu := MU
		if not front and input_frame.drift:
			mu = HANDBRAKE_REAR_MU
		var lat_f := clampf(-lat_v * C_LAT, -mu * load, mu * load)
		var long_f := 0.0
		var v_long := pv.dot(wfwd)
		if not front and input_frame.throttle > 0.0:
			long_f += mass * spec.engine_accel * spec.accel_multiplier(maxf(fwd_speed, 0.0) / spec.max_speed) * input_frame.throttle * 0.5
		if input_frame.brake > 0.0:
			if fwd_speed > 0.5:
				long_f -= signf(v_long) * mass * spec.brake_force * input_frame.brake * 0.25
			else:
				long_f -= mass * spec.reverse_accel * input_frame.brake * 0.25
		if not front and input_frame.drift:
			long_f -= signf(v_long) * mass * spec.handbrake_decel * 0.5
		long_f -= signf(v_long) * mass * (spec.rolling_resistance + spec.drag * v_long * v_long) * 0.25
		# friction circle
		var total := Vector2(long_f, lat_f)
		if total.length() > mu * load:
			total = total.normalized() * mu * load
		apply_force(wfwd * total.x + wlat * total.y, r)
