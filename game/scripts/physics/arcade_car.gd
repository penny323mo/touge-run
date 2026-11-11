class_name ArcadeCar
extends CharacterBody3D
## CharacterBody3D host for CarDynamics (ADR-PHY-001 candidate A).
## Collision/ground handled by the engine; driving model is the pure CarDynamics step.
## Visual meshes are children of `visual_root` and never affect collision.

signal wall_hit(impact_speed: float)
signal was_reset

@export var spec: CarSpec
var look: Dictionary = {}   ## {"body", "paint"} — see CarCatalog

const GRAVITY := 9.81
const FALL_RESET_Y := -30.0
const MAX_VISUAL_STEER := 0.3   ## rad (≈17°) shown on the front wheels
const MAX_VISUAL_SPIN := 14.0   ## rad/s shown on the wheels (≈13°/frame at 60 fps)
const GROUND_PRESS := 1.0  ## m/s into the floor while grounded

var state: CarState = CarState.new()
var input_frame: VehicleInputFrame = VehicleInputFrame.new()
var telemetry: CarTelemetry = CarTelemetry.new()
var spawn_transform: Transform3D = Transform3D.IDENTITY
var visual_root: Node3D
var _up: Vector3 = Vector3.UP
var _vy: float = 0.0
var _wheels_front: Array[Node3D] = []
var _wheels_all: Array[Node3D] = []
var _wheel_spin: float = 0.0
var _body_mesh: Node3D
var _touching_wall: bool = false
var _vel: Vector3 = Vector3.ZERO
var _was_on_floor: bool = false


func _ready() -> void:
	if spec == null:
		spec = CarSpec.new()
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(40.0)
	floor_stop_on_slope = false
	wall_min_slide_angle = deg_to_rad(10.0)
	safe_margin = 0.02
	spawn_transform = global_transform
	state.reset(global_rotation.y)
	if get_node_or_null("Visual") == null:
		CarVisualBuilder.build(self, spec, look)
	visual_root = get_node("Visual")
	_body_mesh = visual_root.get_node("Body")
	for w: Node3D in visual_root.get_node("Wheels").get_children():
		_wheels_all.append(w)
		if w.name.begins_with("F"):
			_wheels_front.append(w)


func set_input(frame: VehicleInputFrame) -> void:
	input_frame = frame


func _physics_process(dt: float) -> void:
	if input_frame.reset:
		reset_to_spawn()
		input_frame.reset = false
		return

	var on_floor := is_on_floor()
	var target_up := get_floor_normal() if on_floor else Vector3.UP
	# nlerp, not slerp: slerp builds a rotation axis from the cross product, which is numerically
	# unstable when the two normals are almost parallel (i.e. nearly always on gentle roads).
	_up = _up.lerp(target_up, 1.0 - exp(-10.0 * dt)).normalized()
	# Physics basis follows the actual floor normal; smoothing is visual only.
	var b := _basis_for(state.heading, target_up)
	var fwd := -b.z
	var right := b.x

	# The car owns its velocity (_vel). Engine post-slide velocity is not fed back except at walls:
	# on slopes Godot returns a re-projected velocity whose re-decomposition bleeds speed every tick.
	var v := _vel
	if on_floor:
		if _was_on_floor:
			v = _project_keep_speed(v, target_up)       # following the road: keep speed
		else:
			v = v - target_up * v.dot(target_up)        # landing: vertical speed is lost, not converted
	state.v_fwd = v.dot(fwd)
	state.v_lat = v.dot(right)
	var slope_accel := -GRAVITY * fwd.y if on_floor else 0.0

	CarDynamics.step(state, spec, input_frame, dt, on_floor, slope_accel)

	if on_floor:
		_vy = 0.0
		v = fwd * state.v_fwd + right * state.v_lat
	else:
		_vy = v.y - GRAVITY * dt
		v = fwd * state.v_fwd + right * state.v_lat
		v.y = _vy
	global_transform.basis = b
	visual_root.global_basis = _basis_for(state.heading, _up)
	# Small press into the road: Godot disables floor snap when velocity points upward (uphill),
	# which would otherwise make the car float off every ascending slope.
	velocity = v - target_up * GROUND_PRESS if on_floor else v
	move_and_slide()
	if on_floor and not is_on_floor():
		# Glue to the road over crests / slope changes (snap within floor_snap_length, any velocity).
		apply_floor_snap()
	_vel = _handle_walls(v, dt)
	_was_on_floor = on_floor

	if global_position.y < FALL_RESET_Y:
		reset_to_spawn()
	_update_telemetry(on_floor)
	_update_visuals(dt)


func _handle_walls(v: Vector3, dt: float) -> Vector3:
	var touching := false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if absf(n.y) > 0.6:
			continue  # floor/ceiling
		n.y = 0.0
		n = n.normalized()
		# Deflect the nose along the wall. Yaw is proportional to speed, so without this a car
		# pressed nose-first into a rail at ~0 km/h could never steer away (only reverse out).
		var nose := -global_transform.basis.z
		nose.y = 0.0
		nose = nose.normalized()
		var nose_into := nose.dot(n)
		if nose_into < -0.05:
			var tangent := nose - n * nose_into
			if tangent.length() > 0.15:  # not (nearly) head-on
				state.heading = rotate_toward(state.heading, atan2(-tangent.x, -tangent.z), spec.wall_align_rate * dt)
		var into := v.dot(n)
		if into >= 0.0:
			touching = true
			continue
		var impact := -into
		v -= n * into  # remove the into-wall component (no bounce)
		if impact > 0.5:
			var spd := maxf(v.length() + impact, 1.0)
			v *= clampf(1.0 - spec.wall_friction * impact / spd, 0.4, 1.0)
			state.yaw_rate *= spec.wall_yaw_damping
			if not _touching_wall:
				telemetry.wall_hits += 1  # count contact episodes, not frames
				wall_hit.emit(impact)
		touching = true
	_touching_wall = touching
	return v


static func _project_keep_speed(v: Vector3, n: Vector3) -> Vector3:
	var p := v - n * v.dot(n)
	var l := p.length()
	return p * (v.length() / l) if l > 1e-4 else p


func reset_to_spawn(t: Transform3D = spawn_transform) -> void:
	global_transform = t
	velocity = Vector3.ZERO
	_vel = Vector3.ZERO
	_was_on_floor = false
	_vy = 0.0
	_up = Vector3.UP
	_touching_wall = false
	state.reset(t.basis.get_euler().y)
	telemetry.resets += 1
	was_reset.emit()


static func _basis_for(heading: float, up: Vector3) -> Basis:
	var fwd_flat := Vector3(-sin(heading), 0.0, -cos(heading))
	var fwd := (fwd_flat - up * fwd_flat.dot(up)).normalized()
	var right := fwd.cross(up).normalized()
	return Basis(right, up, -fwd)


func _update_telemetry(on_floor: bool) -> void:
	telemetry.speed_kmh = state.speed() * 3.6
	telemetry.forward_speed_mps = state.v_fwd
	telemetry.lateral_speed_mps = state.v_lat
	telemetry.slip_angle_deg = rad_to_deg(state.slip_angle)
	telemetry.yaw_rate = state.yaw_rate
	telemetry.on_ground = on_floor
	telemetry.drift_state = CarState.Drift.keys()[state.drift_state]
	telemetry.position = global_position


func _update_visuals(dt: float) -> void:
	# Visual wheel rotation. At 60 fps a 5-spoke rim strobes ("wagon-wheel" effect) once it turns more
	# than ~1/3 of a spoke gap per frame, which reads as the rim warping. So the visible spin rate is
	# capped, and a motion-blur disc fades in over the spokes as real wheel speed rises.
	var omega := state.v_fwd / spec.wheel_radius
	_wheel_spin += clampf(omega, -MAX_VISUAL_SPIN, MAX_VISUAL_SPIN) * dt
	var blur := smoothstep(MAX_VISUAL_SPIN * 0.8, MAX_VISUAL_SPIN * 3.0, absf(omega))
	for w in _wheels_all:
		var spin := w.get_node("Spin") as Node3D
		spin.rotation.x = -_wheel_spin
		var disc := w.get_node_or_null("Blur") as MeshInstance3D
		if disc != null:
			disc.visible = blur > 0.02
			(disc.material_override as StandardMaterial3D).albedo_color.a = blur * 0.82
	# Shown steering lock is capped: at the physical 31° the front wheels of this tight-arched body
	# swing out through the wings and read as bent/deformed wheels. Handling is unaffected.
	var shown := clampf(state.steer_angle, -MAX_VISUAL_STEER, MAX_VISUAL_STEER)
	for w in _wheels_front:
		w.rotation.y = shown
	# Body roll / pitch: visual only.
	var lat_acc := state.v_fwd * state.yaw_rate
	var roll := clampf(-lat_acc * 0.006, -0.07, 0.07)
	var pitch := 0.0
	if input_frame.brake > 0.0 and state.v_fwd > 1.0:
		pitch = -0.035 * input_frame.brake
	elif input_frame.throttle > 0.0:
		pitch = 0.015 * input_frame.throttle
	var k := 1.0 - exp(-8.0 * dt)
	if has_meta("tail_material"):
		var braking := input_frame.brake > 0.0 or input_frame.drift
		(get_meta("tail_material") as StandardMaterial3D).emission_energy_multiplier = 3.2 if braking else 0.9
	_body_mesh.rotation.z = lerpf(_body_mesh.rotation.z, roll, k)
	_body_mesh.rotation.x = lerpf(_body_mesh.rotation.x, pitch, k)
