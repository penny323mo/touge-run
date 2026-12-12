class_name ArcadeCar
extends CharacterBody3D
## CharacterBody3D host for CarDynamics (ADR-PHY-001 candidate A).
## Collision/ground handled by the engine; driving model is the pure CarDynamics step.
## Visual meshes are children of `visual_root` and never affect collision.

signal wall_hit(impact_speed: float)
signal was_reset

@export var spec: CarSpec
var look: Dictionary = {}   ## {"body", "paint"} — see CarCatalog
var assist_path: TrackPath    ## optional: enables the road-following assist
var assist_braking: bool = false   ## true on ticks where the corner-entry assist is slowing the car
var _assist_idx: int = -1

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
var _coats: Array[ShaderMaterial] = []
var _open_sky := 1.0
var _touching_wall: bool = false
var _rail_t: float = 0.0                 ## s since the last rail contact (bouncing along a rail still grinds)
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
	for part: MeshInstance3D in _body_mesh.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for surface in part.mesh.get_surface_count():
			var material := part.get_active_material(surface)
			var coat := material.next_pass as ShaderMaterial if material != null else null
			if coat != null and coat.shader == preload("res://game/assets/shaders/car_coat.gdshader") and not _coats.has(coat):
				_coats.append(coat)
	for w: Node3D in visual_root.get_node("Wheels").get_children():
		_wheels_all.append(w)
		if w.name.begins_with("F"):
			_wheels_front.append(w)


## Only fade the outdoor reflection. The base material still catches the actual tunnel lamps.
func update_sky_reflection(inside: bool, dt: float) -> void:
	var target := 0.0 if inside else 1.0
	if _open_sky == target:
		return
	_open_sky = move_toward(_open_sky, target, dt * 5.0)
	for coat in _coats:
		coat.set_shader_parameter("open_sky", _open_sky)


func set_input(frame: VehicleInputFrame) -> void:
	input_frame = frame


func _physics_process(dt: float) -> void:
	if input_frame.reset:
		# Standalone use (tests, proving ground without a race): reset to spawn. In a race the
		# main scene intercepts the reset flag first and recovers the car on the road instead.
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

	var assist_yaw := _assist_yaw()
	var v_before := state.speed()
	CarDynamics.step(state, spec, input_frame, dt, on_floor, slope_accel, assist_yaw, _inside_yaw_limit())
	_corner_scrub(dt, v_before)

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


## Road-following assist: the car takes a share of the bend it is in (and of the one just ahead) by
## itself, and eases its nose back along the road when the steering is centred. Keeps touch driving
## relaxed without taking the corner away from the player. 0 when no track path is attached.
func _assist_yaw() -> float:
	if assist_path == null or spec.assist_strength <= 0.0 or state.v_fwd < 3.0:
		return 0.0
	_assist_idx = assist_path.nearest_index(global_position, _assist_idx)
	var ahead := mini(_assist_idx + int(state.v_fwd * 0.3 / TrackPath.DS), assist_path.count() - 1)
	var k := (assist_path.curvature[_assist_idx] + assist_path.curvature[ahead]) * 0.5
	var yaw := spec.assist_strength * state.v_fwd * k
	if absf(input_frame.steer) < 0.15 and state.drift_state != CarState.Drift.INITIATING:
		# Hands off the steering: bring the nose back along the road. Strongest while gathering up a
		# slide (otherwise the car leaves a drift still pointing at the inside rail).
		var err := wrapf(assist_path.headings[ahead] - state.heading, -PI, PI)
		if absf(err) < 0.9:    # never fight a spin or a U-turn
			yaw += spec.assist_strength * (1.6 if state.drift_state == CarState.Drift.GRIP else 5.0) * err
	return yaw


## In a bend, holding full steering would turn the car tighter than the road and into the inside
## rail (most visible with a keyboard or a stick held at the stop). Limit the turn-in rate to a bit
## more than the road needs, tightening to exactly the road's rate as the car nears the inside edge.
func _inside_yaw_limit() -> Vector2:
	var lim := Vector2(-INF, INF)
	if assist_path == null or spec.assist_strength < 0.3 or _assist_idx < 0 or state.v_fwd < 5.0:
		return lim                              # normal assist: the player can over-rotate and hit the inside rail
	var ahead := mini(_assist_idx + 3, assist_path.count() - 1)
	var k := assist_path.curvature[_assist_idx]
	if absf(assist_path.curvature[ahead]) > absf(k):
		k = assist_path.curvature[ahead]
	if absf(k) < 0.01:
		return lim
	var lat := (global_position - assist_path.positions[_assist_idx]).dot(assist_path.right(_assist_idx))
	var inside := -lat * signf(k)                       # metres towards the inside of the bend
	# ...and also once the nose already points well inside the road direction (over-rotation).
	var nose_in := wrapf(state.heading - assist_path.headings[_assist_idx], -PI, PI) * signf(k)
	var tighten := maxf(smoothstep(0.4, 2.4, inside), smoothstep(deg_to_rad(12.0), deg_to_rad(32.0), nose_in))
	var allowed := absf(state.v_fwd * k) * lerpf(1.8, 0.9, tighten) + 0.15 * (1.0 - tighten)
	if k > 0.0:
		lim.y = allowed
	else:
		lim.x = -allowed
	return lim


## Corner-entry assist: eases the car down, in time, to the fastest speed the bends ahead can be
## DRIFTED at (well above the grip limit). A flat-out player still has to throw the car into the
## corner; braking earlier and harder is still what keeps it on the grip line. Planned over the
## braking distance, so the slowing starts before the corner instead of in the wall.
func _corner_scrub(dt: float, v_before: float) -> void:
	assist_braking = false
	if assist_path == null or spec.drift_corner_brake <= 0.0 or _assist_idx < 0 or state.v_fwd < 5.0:
		return
	var v := state.speed()
	var a := spec.drift_corner_brake
	var horizon := int((v * v / (2.0 * a) + 20.0) / TrackPath.DS)
	var last := mini(_assist_idx + horizon, assist_path.count() - 1)
	var allowed := INF
	for i in range(_assist_idx, last + 1):
		var k := absf(assist_path.curvature[i])
		if k < 0.002:
			continue
		var corner_v2 := spec.drift_max_lateral_accel * 0.7 / k
		allowed = minf(allowed, sqrt(corner_v2 + 2.0 * a * 0.8 * float(i - _assist_idx) * TrackPath.DS))
	if v > allowed:
		# Measured from the speed BEFORE this tick's engine force, so a pinned throttle cannot
		# cancel part of the assist (it used to: 14 m/s² asked, ~8 delivered, corner entered too fast).
		var f := minf(maxf(v_before - a * dt, allowed) / v, 1.0)
		state.v_fwd *= f
		state.v_lat *= f
		assist_braking = true


func _handle_walls(v: Vector3, dt: float) -> Vector3:
	var touching := false
	var pressing := false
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
		pressing = pressing or impact > 0.3
		v -= n * into  # remove the into-wall component (no bounce)
		if impact > 0.5:
			var spd := maxf(v.length() + impact, 1.0)
			v *= clampf(1.0 - spec.wall_friction * impact / spd, 0.44, 1.0)     # rail penalty 20 % lighter than B130 (Penny 2026-11-18)
			state.yaw_rate *= spec.wall_yaw_damping
			if not _touching_wall:
				telemetry.wall_hits += 1  # count contact episodes, not frames
				state.boost_time = 0.0
				wall_hit.emit(impact)
		touching = true
	_rail_t = 0.0 if touching else _rail_t + dt
	if pressing or _rail_t < 0.25:
		v *= exp(-spec.wall_scrape * dt)        # leaning on / bouncing along the rail: speed bleeds away
	_touching_wall = touching
	return v


## Outside push (versus mode: soft contact with the other car). Changes the velocity the car owns.
func nudge(dv: Vector3) -> void:
	_vel += dv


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
	_assist_idx = -1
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
	telemetry.boost = state.boost_time > 0.0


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
		var braking := input_frame.brake > 0.0 or input_frame.drift or assist_braking
		(get_meta("tail_material") as StandardMaterial3D).emission_energy_multiplier = 3.2 if braking else float(get_meta("tail_rest", 0.9))
	_body_mesh.rotation.z = lerpf(_body_mesh.rotation.z, roll, k)
	_body_mesh.rotation.x = lerpf(_body_mesh.rotation.x, pitch, k)
