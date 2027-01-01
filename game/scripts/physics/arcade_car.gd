class_name ArcadeCar
extends CharacterBody3D
## CharacterBody3D host for CarDynamics (ADR-PHY-001 candidate A).
## Collision/ground handled by the engine; driving model is the pure CarDynamics step.
## Visual meshes are children of `visual_root` and never affect collision.

signal wall_hit(impact_speed: float)
signal was_reset

@export var spec: CarSpec
var look: Dictionary = {}   ## {"body", "paint"} — see CarCatalog
var runoff: LisboaRunoff
var assist_path: TrackPath    ## optional: enables the road-following assist
var assist_braking: bool = false   ## true on ticks where the corner-entry assist is slowing the car
var _assist_idx: int = -1

const GRAVITY := 9.81
const FLOOR_STEP_COS := cos(deg_to_rad(1.5))
const FALL_RESET_Y := -30.0
const MAX_VISUAL_STEER := 0.3   ## rad (≈17°) shown on the front wheels
const BIKE_STEER := 0.08       ## clearance between the front tyre and fork
const BIKE_CROWN := 0.082      ## tread arc radius in tools/vehicles/motorbike.hpp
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
var _tyre_radius: float
var _body_mesh: Node3D
var _wheel_set: Node3D
var _body_travel := 1.0
var _coats: Array[ShaderMaterial] = []
var _paint: Array[StandardMaterial3D] = []
var _day_colours: Array[Color] = []
var _day_roughness: Array[float] = []
var _crowns: Image
var _crown_uv := Vector3.ZERO
var _sun_offset := Vector2.ZERO
var _sun_cast := 0.0
var sun_cover := -1.0  ## negative when using the streaming canopy or real shadows
var _shadow_mix := 0.0
var _light_index := -1
var _guia_probes := false
var _c1_length := 0.
var _guia_gates: Array = []
var _near_gate := -1
var _open_sky := 1.0
# The base material is lit as well as its reflection pass. Cache its daylight
# values once per car so a low sun cannot punch through a closed C1 tunnel.
var _tunnel_finish: Array[StandardMaterial3D] = []
var _tunnel_sun: Array[Vector3] = []
var _stop_lit := false
var _contact: ShaderMaterial
## Small separations between the tyres re-gripping and the nose turning parallel
## belong to one contact. Count feedback once but keep physics active throughout.
var _wall_normal := Vector3.ZERO
var _wall_gap_s := 0.0
var _wall_peak := 0.0
var _wall_pressure := false
var _rail_load: float = 0.0    ## accumulated inward impulses (m/s)
var _crash_time: float = 0.0   ## remaining heavy-impact slowdown (s)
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
	_tyre_radius = float(visual_root.get_meta("wheel_radius", spec.wheel_radius))
	_body_mesh = visual_root.get_node("Body")
	var card := visual_root.get_node_or_null("ContactShadow") as MeshInstance3D
	if card != null:
		_contact = card.material_override as ShaderMaterial
	for part: MeshInstance3D in _body_mesh.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for surface in part.mesh.get_surface_count():
			var material := part.get_active_material(surface)
			var coat := material.next_pass as ShaderMaterial if material != null else null
			if coat != null and coat.shader == preload("res://game/assets/shaders/car_coat.gdshader") and not _coats.has(coat):
				_coats.append(coat)
				if material is StandardMaterial3D and material.clearcoat_enabled:
					_paint.append(material)
					_day_colours.append(material.albedo_color)
					_day_roughness.append(material.roughness)
	_wheel_set = visual_root.get_node("Wheels")
	# Keep the lowest splitter or tray above the road when braking mid-corner.
	match look.get("body", ""):
		"concept", "sprint", "roadster":
			_body_travel = 0.65
		"apex", "vector":
			_body_travel = 0.45
		"kart", "formula", "grandprix":
			_body_travel = 0.18
	for w: Node3D in _wheel_set.get_children():
		_wheels_all.append(w)
		if w.name.begins_with("F"):
			_wheels_front.append(w)


## The contact card follows chassis yaw and road grade. Only extend it when
## there is direct sunlight and no real-time shadow map.
func set_sun_shadow(direction: Vector3, opacity: float, city_cover := false) -> void:
	# Static city shade is baked even when the car has a real shadow.
	_sun_cast = .48 if city_cover and opacity<=0. else opacity
	if _sun_cast <= 0.0:
		# A quality change can replace baked light with real shadows mid-corner.
		if _shadow_mix > 0.0:
			_apply_sun_cover(0.0)
		sun_cover = -1.0
	_sun_offset = Vector2(direction.x, direction.z) * (7.5 / maxf(direction.y, 0.24))
	if _contact != null:
		_contact.set_shader_parameter("to_sun", direction)
		_contact.set_shader_parameter("cast_strength", opacity)


func set_c1_domes(texture: Texture2D, length: float) -> void:
	_c1_length = length
	_light_index = -1
	for coat in _coats:
		coat.set_shader_parameter("guia_domes", texture)
		coat.set_shader_parameter("dome_grid", Vector2(72.,48.))
		coat.set_shader_parameter("guia_pitch", length / (72.*48.))


func use_sidewall_lamps() -> void:
	if not _tunnel_finish.is_empty():
		return
	if has_meta("gt_glass_base"):
		CarVisualBuilder.set_gt_glass_response(get_meta("gt_glass_base"), true)
	for part: MeshInstance3D in _body_mesh.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for j in part.mesh.get_surface_count():
			var base := part.get_active_material(j) as StandardMaterial3D
			if base == null or _tunnel_finish.has(base) or not _coats.has(base.next_pass):
				continue
			_tunnel_finish.append(base)
			_tunnel_sun.append(Vector3(base.metallic_specular, base.metallic, base.clearcoat))


## Fade outdoor lighting at the portal. The base still catches the actual tunnel lamps.
func update_sky_reflection(inside: bool, dt: float) -> void:
	var target := 0.0 if inside else 1.0
	if _open_sky == target:
		return
	_open_sky = move_toward(_open_sky, target, dt * 5.0)
	for j in _tunnel_finish.size():
		var surface := _tunnel_finish[j]
		var sunlight := _tunnel_sun[j] * _open_sky
		surface.metallic_specular = sunlight.x
		surface.metallic = sunlight.y
		if surface.clearcoat_enabled:
			surface.clearcoat = sunlight.z
	if not _tunnel_finish.is_empty():
		_apply_sun_cover(_shadow_mix)
	if _contact != null:
		_contact.set_shader_parameter("open_sky", _open_sky)
	for coat in _coats:
		coat.set_shader_parameter("open_sky", _open_sky)


func set_street(texture: Texture2D, projection: Vector4, terrain: bool = false) -> void:
	if has_meta("gt_glass_base"):
		CarVisualBuilder.set_gt_glass_response(get_meta("gt_glass_base"), terrain)
	for coat in _coats:
		coat.set_shader_parameter("street_roofs", texture)
		coat.set_shader_parameter("street_uv", projection)
		coat.set_shader_parameter("street_relief", terrain)


## One immutable texture for all vehicles. Each car keeps its own
## position on the road, so an opponent never borrows the player's dome.
func set_guia_domes(texture: Texture2D, signed_lap: float, gates: Array) -> void:
	_guia_probes = true
	_guia_gates = gates
	_near_gate = -1
	_light_index = -1
	for coat in _coats:
		coat.set_shader_parameter("guia_domes", texture)
		coat.set_shader_parameter("guia_gate", Vector4.ZERO)
		coat.set_shader_parameter("guia_crossings", GuiaScenery.CROSSINGS)
		coat.set_shader_parameter("guia_span", GuiaScenery.DECK)
		coat.set_shader_parameter("guia_pitch", signed_lap / (48.0 * 32.0))


# The two closest frames are 54 m apart. Only one can be within this
# local window. Update the uniforms just on entry and exit.
func _set_guia_gate(centre: Vector3) -> void:
	var active := -1
	var nearest := 26.0 * 26.0
	for i in _guia_gates.size():
		var d := centre.distance_squared_to(_guia_gates[i].centre)
		if d < nearest:
			active = i
			nearest = d
	if active == _near_gate:
		return
	_near_gate = active
	for coat in _coats:
		coat.set_shader_parameter("guia_gate", _guia_gates[active].bounds if active >= 0 else Vector4.ZERO)
		if active >= 0:
			coat.set_shader_parameter("guia_gate_local", _guia_gates[active].local)


func set_canopy(texture: Texture2D, projection: Vector3) -> void:
	_crowns = texture.get_meta("coverage") as Image if texture.has_meta("coverage") else null
	_crown_uv = projection
	if _contact != null:
		_contact.set_shader_parameter("crown_map", texture)
		_contact.set_shader_parameter("crown_uv", projection)
	for coat in _coats:
		coat.set_shader_parameter("crown_map", texture)
		coat.set_shader_parameter("crown_uv", projection)
		if texture.has_meta("leaves"):
			coat.set_shader_parameter("crown", texture.get_meta("leaves"))
			coat.set_shader_parameter("conifer", texture.get_meta("conifer"))


## The opaque paint receives the same projected tree shadow as the road and
## contact card. The clear coat still reflects open sky from other directions.
func _shade_paint(dt: float) -> void:
	if (_crowns == null and sun_cover < 0.0) or (_sun_cast <= 0.0 and _shadow_mix == 0.0):
		return
	var cover := sun_cover if sun_cover >= 0.0 else _canopy_cover()
	var target := cover * _open_sky * minf(1.0, _sun_cast * 2.3)
	var amount := move_toward(_shadow_mix, target, dt * 8.0)
	if absf(amount - _shadow_mix) < 0.012 and (amount == _shadow_mix or amount > 0.0):
		return
	_apply_sun_cover(amount)


func _apply_sun_cover(amount: float) -> void:
	_shadow_mix = amount
	if _contact != null and sun_cover >= 0.0:
		_contact.set_shader_parameter("car_cover", amount)
	for coat in _coats:
		coat.set_shader_parameter("sun_cover", amount)
	var light := Color.WHITE.lerp(Color(0.59, 0.72, 0.90), amount)
	if not _tunnel_finish.is_empty() and _open_sky < 1.:
		light = Color(.43,.47,.50).lerp(light, _open_sky)
	for i in _paint.size():
		_paint[i].albedo_color = _day_colours[i] * light
		_paint[i].roughness = _day_roughness[i] + 0.24 * amount


func _canopy_cover() -> float:
	var hit := Vector2(global_position.x, global_position.z) + _sun_offset
	var uv := (hit - Vector2(_crown_uv.x, _crown_uv.y)) * _crown_uv.z
	var size := _crowns.get_width()
	var p := (uv * size - Vector2.ONE * 0.5).clampf(0.0, size - 1.001)
	var x := int(p.x)
	var y := int(p.y)
	var a := lerpf(_crowns.get_pixel(x, y).r, _crowns.get_pixel(x + 1, y).r, p.x - x)
	var b := lerpf(_crowns.get_pixel(x, y + 1).r, _crowns.get_pixel(x + 1, y + 1).r, p.x - x)
	return smoothstep(0.07, 0.84, lerpf(a, b, p.y - y))


func set_shop_reflections(frontage: Texture2D, street: Vector2) -> void:
	for coat in _coats:
		coat.set_shader_parameter("shop_lights", frontage)
		coat.set_shader_parameter("street", street)


## Sample the road, not the car's heading. The world-space fragment position
## supplies continuous motion between samples, even while sliding sideways.
func set_light_frame(path: TrackPath, i: int, metres: float, fixed_tube: int = 0) -> void:
	if _light_index == i:
		return
	_light_index = i
	var c := path.positions[i]
	var right := path.right(i)*(-1. if fixed_tube<0 else 1.)
	var anchor := Vector4(c.x, c.y, c.z, metres)
	var grade := 0.0
	var station := -1.
	if _guia_probes:
		_set_guia_gate(c)
	if _c1_length>0.:
		var at := path.distance_at(i)
		station = fposmod(_c1_length-at if fixed_tube<0 else at, _c1_length)
	if _guia_probes or _c1_length>0.:
		var tangent := path.forward(i)*(-1. if fixed_tube<0 else 1.)
		grade = tangent.y / maxf(.01, Vector2(tangent.x, tangent.z).length())
	for coat in _coats:
		if station>=0.:
			coat.set_shader_parameter("c1_chainage", station)
		if _guia_probes or _c1_length>0.:
			coat.set_shader_parameter("guia_grade", grade)
		coat.set_shader_parameter("road_anchor", anchor)
		coat.set_shader_parameter("road_right", Vector2(right.x, right.z))
		if fixed_tube != 0:
			if not _tunnel_finish.is_empty():
				coat.set_shader_parameter("tunnel_side", path.rail(i, 1.) + .20)
			else:
				coat.set_shader_parameter("harbour_tube", true)


func set_lamp_reflections(sources: PackedVector3Array, count: int, tint: Vector3) -> void:
	for coat in _coats:
		coat.set_shader_parameter("lamp_positions", sources)
		coat.set_shader_parameter("lamp_count", count)
		coat.set_shader_parameter("lamp_colour", tint)


func body_transform() -> Transform3D:
	return _body_mesh.global_transform


func brake_lights_on() -> bool:
	return input_frame.brake > 0.0 or input_frame.drift or assist_braking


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
	# Guia has very short inside edges. A capsule can report the normal
	# to a single edge, not the slope shared by the two axles.
	if on_floor and runoff != null and global_basis.y.dot(target_up) < FLOOR_STEP_COS:
		target_up = _road_normal(target_up)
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

	# Do not aim for the apex or apply corner scrub on the escape road.
	var off_line := in_runoff()
	var assist_yaw := 0.0 if off_line else _assist_yaw()
	var v_before := state.speed()
	CarDynamics.step(state, spec, input_frame, dt, on_floor, slope_accel, assist_yaw, Vector2(-INF, INF) if off_line else _inside_yaw_limit())
	if off_line:
		assist_braking = false
		_assist_idx = -1
	else:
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


## A rounded tyre or capsule sliding over an edge can report the normal from
## that edge to the shape. Pitching the entire chassis to this vector can
## launch it. On abrupt changes, measure the plane across the wheelbase.
func _road_normal(contact: Vector3) -> Vector3:
	var axle := global_basis.z * spec.wheelbase * 0.5
	var half_track := global_basis.x * spec.width * 0.38
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	var ground := PackedVector3Array()
	for offset: Vector3 in [-axle - half_track, -axle + half_track, axle - half_track, axle + half_track]:
		var hub := global_position + offset
		query.from = hub + Vector3.UP * 0.5
		query.to = hub - Vector3.UP
		var hit := space.intersect_ray(query)
		if hit.is_empty() or (hit.normal as Vector3).y < cos(floor_max_angle):
			return contact
		ground.append(hit.position)
	var side := (ground[1] - ground[0]) + (ground[3] - ground[2])
	var forward := (ground[0] - ground[2]) + (ground[1] - ground[3])
	var normal := side.cross(forward).normalized()
	return normal if normal.y > cos(floor_max_angle) else contact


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
	if assist_path == null or spec.assist_strength < ControlPrefs.MID_ASSIST_STRENGTH or _assist_idx < 0 or state.v_fwd < 5.0 \
			or input_frame.drift or state.drift_state != CarState.Drift.GRIP:
		return lim                              # normal assist: the player can over-rotate and hit the inside rail
	var ahead := mini(_assist_idx + 4, assist_path.count() - 1)
	var k := assist_path.curvature[_assist_idx]
	if absf(assist_path.curvature[ahead]) > absf(k):
		k = assist_path.curvature[ahead]
	if k * input_frame.steer >= 0.0:
		return lim
	if absf(k) < 0.01 and absf(k) * state.v_fwd * state.v_fwd < 0.4 * spec.lateral_limit(state.v_fwd):
		return lim
	var lat := (global_position - assist_path.positions[_assist_idx]).dot(assist_path.right(_assist_idx))
	var inside := -lat * signf(k)                       # metres towards the inside of the bend
	# ...and also once the nose already points well inside the road direction (over-rotation).
	var nose_in := wrapf(state.heading - assist_path.headings[_assist_idx], -PI, PI) * signf(k)
	var margin := assist_path.rail(_assist_idx, lat) - spec.width * 0.5 - inside
	var projected := margin - (state.v_fwd * 0.32 + spec.length * 0.5) * maxf(0.0, sin(nose_in))
	var tighten := 1.0 - smoothstep(0.45, 1.75, projected)
	if tighten <= 0.0:
		return lim
	var follow := absf(assist_path.curvature[mini(_assist_idx + 1, ahead)]) * state.v_fwd
	var allowed := lerpf(absf(state.v_fwd * k) * 1.8 + 0.15, follow * 0.8, tighten)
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


func in_runoff() -> bool:
	return runoff != null and runoff.contains(global_position)


func scraping_wall() -> bool:
	return _wall_pressure or _wall_gap_s > 0.0


## Returns true only for an independent strike. A harder second blow still
## deserves feedback even if we have not yet left this side of the road.
func _register_wall(impact: float, normal: Vector3, dt: float) -> bool:
	_wall_gap_s = maxf(0.0, _wall_gap_s - dt)
	_wall_pressure = impact > 0.03
	if not _wall_pressure:
		return false
	var same := _wall_gap_s > 0.0 and _wall_normal.dot(normal) > 0.5
	if not same and impact <= 0.5:
		return false
	var strike := not same or (impact >= 7.5 and (_wall_peak < 7.5 or impact > _wall_peak + 5.0))
	_wall_normal = normal
	_wall_gap_s = spec.wall_contact_gap
	_wall_peak = impact if not same else maxf(_wall_peak, impact)
	if strike:
		telemetry.wall_hits += 1
		wall_hit.emit(impact)
	return strike


func _handle_walls(v: Vector3, dt: float) -> Vector3:
	var impact := 0.0
	var normal := Vector3.ZERO
	var incoming := v.length()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if absf(n.y) > 0.6:
			continue  # floor/ceiling
		n.y = 0.0
		n = n.normalized()
		var into := -v.dot(n)
		if into > 0.0:
			# Resolve every plane, using only the strongest for feedback at a seam.
			v += n * into
			if into > impact:
				normal = n
				impact = into

	var strike := _register_wall(impact, normal, dt)
	if scraping_wall():
		state.boost_time = 0.0
	if _wall_gap_s > 0.0:
		# Keep unwinding the nose over short gaps while the driver releases the
		# stick. Otherwise each recovery tick steers the tyres back into the rail.
		var nose := Vector3(-sin(state.heading), 0.0, -cos(state.heading))
		var nose_into := nose.dot(_wall_normal)
		var released := absf(input_frame.steer) < 0.15
		# At 90 km/h even 2 degrees of residual toe-in drags the car
		# another 87 cm across the road each second. Finish the alignment.
		if nose_into < (-0.002 if released else -0.05) and (impact > 0.0 or released):
			var tangent := nose - _wall_normal * nose_into
			if tangent.length() > 0.15:
				state.heading = rotate_toward(state.heading, atan2(-tangent.x, -tangent.z), spec.wall_align_rate * dt)

	if strike:
		var severity := smoothstep(1.0, 6.0, impact)
		var loss := spec.wall_friction * impact / (v.length() + impact)
		v *= maxf(0.44, 1.0 - loss * severity)
		state.yaw_rate *= lerpf(1.0, spec.wall_yaw_damping, severity)
		# A glancing slide already lost its inward velocity. Keep recovery drag
		# for a steep strike or enough perpendicular energy to count as a crash.
		var incidence := impact / maxf(incoming, 0.01)
		var crash := maxf(smoothstep(0.43, 0.68, incidence), smoothstep(10.5, 14.0, impact))
		# A fast car sweeps more of the barrier during a strike. Normal impulse
		# times approach speed estimates the work of that friction per unit mass.
		crash = maxf(crash, smoothstep(260.0, 405.0, impact * incoming))
		_crash_time = maxf(_crash_time, 0.55 * smoothstep(7.5, 12.0, impact) * crash)
	var drag := minf(_crash_time, dt)
	_crash_time -= drag

	# Keep wall riding expensive even though repeated impulses are silent.
	_rail_load = maxf(_rail_load - 7.5 * dt, 0.0)
	if impact > 0.0:
		_rail_load = minf(_rail_load + minf(impact, 1.0), 3.5)
		var grind := smoothstep(1.15, 3.5, _rail_load) * smoothstep(0.03, 0.25, impact)
		drag = maxf(drag, grind * dt)
	if drag > 0.0:
		v *= exp(-spec.wall_scrape * drag)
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
	_wall_gap_s = 0.0
	_wall_pressure = false
	_wall_normal = Vector3.ZERO
	_wall_peak = 0.0
	_rail_load = 0.0
	_crash_time = 0.0
	_assist_idx = -1
	state.reset(t.basis.get_euler().y)
	if _wheel_set != null and spec.two_wheeler:
		_bank_motorcycle(0.0)
		for wheel in _wheels_front:
			wheel.rotation.y = 0.0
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


## The tyre has a rounded shoulder. Rolling the chassis around the centre of
## that arc keeps both tyres on the road at full lean. The shadow card stays
## on the road plane. The rider, caster and front fork move with the frame.
func _bank_motorcycle(angle: float) -> void:
	var pivot := Vector3.UP * BIKE_CROWN
	var bank := Basis(Vector3.BACK, angle)
	_body_mesh.transform = Transform3D(bank, pivot - bank * pivot)
	_wheel_set.transform = _body_mesh.transform


func _update_visuals(dt: float) -> void:
	_shade_paint(dt)
	# Visual wheel rotation. At 60 fps a 5-spoke rim strobes ("wagon-wheel" effect) once it turns more
	# than ~1/3 of a spoke gap per frame, which reads as the rim warping. So the visible spin rate is
	# capped, and a motion-blur disc fades in over the spokes as real wheel speed rises.
	var omega := state.v_fwd / _tyre_radius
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
	var lock := BIKE_STEER if spec.two_wheeler else MAX_VISUAL_STEER
	var shown := clampf(state.steer_angle, -lock, lock)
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
		var braking := brake_lights_on()
		if _stop_lit != braking:
			_stop_lit = braking
			(get_meta("tail_material") as StandardMaterial3D).emission_energy_multiplier = 1.95 if braking else float(get_meta("tail_rest", 0.9))
			if has_meta("back_glass"):
				(get_meta("back_glass") as ShaderMaterial).set_shader_parameter("stop_light", braking)
	if spec.two_wheeler:
		_bank_motorcycle(state.lean_angle)
		return
	_body_mesh.rotation.z = lerpf(_body_mesh.rotation.z, roll * _body_travel, k)
	_body_mesh.rotation.x = lerpf(_body_mesh.rotation.x, pitch * _body_travel, k)
