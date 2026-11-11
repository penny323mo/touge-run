class_name VehicleBodyProto
extends VehicleBody3D
## ADR-PHY-001 candidate C: Godot built-in VehicleBody3D, reasonable (not exhaustively tuned) params.

var spec: CarSpec
var input_frame: VehicleInputFrame = VehicleInputFrame.new()
var _rear: Array[VehicleWheel3D] = []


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
	for d: Array in [[-hx, hz, true], [hx, hz, true], [-hx, -hz, false], [hx, -hz, false]]:  # front = +Z
		var w := VehicleWheel3D.new()
		w.position = Vector3(d[0], 0.6, d[1])
		w.use_as_steering = d[2]
		w.use_as_traction = not d[2]
		w.wheel_radius = spec.wheel_radius
		w.wheel_rest_length = 0.45
		w.suspension_travel = 0.3
		w.suspension_stiffness = 40.0
		w.suspension_max_force = 12000.0
		w.damping_compression = 0.9
		w.damping_relaxation = 1.2
		w.wheel_friction_slip = 2.2
		w.wheel_roll_influence = 0.2
		add_child(w)
		if not d[2]:
			_rear.append(w)


func set_input(f: VehicleInputFrame) -> void:
	input_frame = f


func _physics_process(_dt: float) -> void:
	var fwd_speed := linear_velocity.dot(global_transform.basis.z)  # VehicleBody3D drives along local +Z
	var ratio := clampf(absf(fwd_speed) / spec.max_speed, 0.0, 1.0)
	steering = -input_frame.steer * lerpf(spec.steering_limit, spec.steering_limit_high_speed, ratio)
	engine_force = mass * spec.engine_accel * spec.accel_multiplier(maxf(fwd_speed, 0.0) / spec.max_speed) * input_frame.throttle
	if input_frame.brake > 0.0 and fwd_speed < 0.5:
		engine_force = -mass * spec.reverse_accel * input_frame.brake
		brake = 0.0
	else:
		brake = input_frame.brake * 60.0
	for w in _rear:
		w.wheel_friction_slip = 0.9 if input_frame.drift else 2.2
		w.brake = 30.0 if input_frame.drift else 0.0
