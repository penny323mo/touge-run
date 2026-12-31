class_name ChaseCamera
extends Camera3D
## Third-person chase camera (Master Plan §7). Frame-rate-independent smoothing; blends
## follow direction between heading and velocity while drifting so the road stays visible.

@export var distance: float = 5.8
var ignore: Array[RID] = []          ## bodies the wall-avoidance ray passes through (the rival car)
@export var height: float = 2.65
@export var look_ahead: float = 6.8
@export var fov_min: float = 58.0
@export var fov_max: float = 77.0   ## wide at top speed: the main sense-of-speed cue
@export var follow_rate: float = 7.0      ## 1/s
@export var direction_rate: float = 4.0   ## 1/s

const DEFAULT_FRAME := Vector3i(2, 3, 4)
var framing := DEFAULT_FRAME
var steady := false
var target: ArcadeCar
## Dev/photo aid: rotates the camera around the car (degrees, 0 = behind). Not a gameplay feature.
var orbit_deg: float = 0.0
## Front view: the camera rides on the nose of the car and looks where the car points.
var hood: bool = false
var _dir: Vector3 = Vector3.FORWARD
var _aim := Vector2.ZERO  ## metres right and up at the look point
var _previous_speed := 0.0
var _fov_v: float = 58.0   ## designed vertical FOV before the screen-shape correction
## 0..1: how upright the screen is (0 = landscape, 1 = opened foldable held upright). The camera then
## sits higher and looks further down so the car rides above the touch controls instead of under them.
var _tall: float = 0.0


func _ready() -> void:
	# The screen is beyond the helmet. Clip only the rider's visor.
	if target != null and target.spec != null and target.spec.two_wheeler:
		near = maxf(near, 0.205)


func load_preferences() -> void:
	set_framing(Vector3i(SaveService.number("cam_distance", DEFAULT_FRAME.x),
		SaveService.number("cam_height", DEFAULT_FRAME.y), SaveService.number("cam_ahead", DEFAULT_FRAME.z)),
		SaveService.option("cam_steady", false))


func set_framing(steps: Vector3i, stabilise: bool) -> void:
	framing = steps.clampi(0, 10)
	distance = 5.2 + 0.3 * framing.x
	height = 2.2 + 0.15 * framing.y
	look_ahead = 4.4 + 0.6 * framing.z
	steady = stabilise
	_reset_aim()
	if steady:
		h_offset = 0.0
		v_offset = 0.0


func save_preferences() -> bool:
	return SaveService.set_options({"cam_distance": framing.x, "cam_height": framing.y,
		"cam_ahead": framing.z, "cam_steady": steady, "hood_view": hood})


## Account for the overhang of the single-seat wings and the much shorter
## kart and bike. Leave saved distance and height steps unchanged.
func chase_arm() -> Vector2:
	var arm := Vector2(distance, height)
	if target.spec.two_wheeler:
		return arm - Vector2(1.62, 0.65)
	match target.spec.car_id:
		"kart":
			return arm - Vector2(1.82, 0.77)
		"formula", "grandprix":
			return arm + Vector2((target.spec.length - 4.22) * 0.5, 0.0)
	return arm


## Keep the rear tyres in frame even at the highest, closest setting.
## The normal speed-dependent field of view takes over once it is wider.
func chase_fov(ratio: float) -> float:
	var depth := distance
	var elevation := height
	var lip := 0.2
	var low := target.spec.car_id in ["formula", "grandprix"]
	if low or target.spec.two_wheeler or target.spec.car_id == "kart":
		var arm := chase_arm()
		depth = arm.x
		elevation = arm.y
		lip = 0.05
	var pitch := atan2(elevation - 0.75, depth + look_ahead)
	var rear := atan2(elevation - lip, depth - target.spec.length * 0.5)
	var minimum := 2.0 * rad_to_deg(rear - pitch) + (8.3 if low else 3.0)
	return clampf(lerpf(fov_min, fov_max, ratio), minimum, ScreenFit.MAX_FOV)


func preview() -> void:
	var ratio := clampf(target.state.speed() / target.spec.max_speed, 0.0, 1.0)
	_fov_v = lerpf(fov_min + 8.0, fov_max + 6.0, ratio) if hood else chase_fov(ratio)
	if hood:
		_hood_view(0.0)
	else:
		var vp := get_viewport().get_visible_rect().size
		fov = ScreenFit.fov_for_aspect(_fov_v, vp.x / maxf(vp.y, 1.0))
		snap_to_target()


func snap_to_target() -> void:
	if target == null:
		return
	_reset_aim()
	_dir = -target.global_transform.basis.z
	_dir.y = 0.0
	_dir = _dir.normalized()
	global_position = _desired_position()
	look_at(_look_point(), Vector3.UP)


func _physics_process(dt: float) -> void:
	if target == null:
		return
	_update_aim(dt)
	if hood and orbit_deg == 0.0:
		_hood_view(dt)
		return
	var heading_dir := -target.global_transform.basis.z
	heading_dir.y = 0.0
	heading_dir = heading_dir.normalized()
	var vel := target.velocity
	vel.y = 0.0
	var want := heading_dir
	if vel.length() > 3.0:
		# Drift: lean toward travel direction (35%) so the camera doesn't swing with the nose.
		var drifting := target.state.drift_state != CarState.Drift.GRIP
		want = heading_dir.lerp(vel.normalized(), 0.35 if drifting else 0.1).normalized()
	var blended := _dir.lerp(want, 1.0 - exp(-direction_rate * dt))
	if blended.length() > 0.001:   # nlerp (see ArcadeCar); keep the old direction if exactly opposed
		_dir = blended.normalized()

	var desired := _desired_position()
	# Wall / hill avoidance: pull in front of obstacles between car and camera.
	var from := target.global_position + Vector3.UP * 1.2
	var q := PhysicsRayQueryParameters3D.create(from, desired)
	q.exclude = [target.get_rid()] + ignore
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		desired = hit.position + (from - hit.position).normalized() * 0.4
	# Move with the car first, then ease the remaining offset. A plain lerp trails the target by
	# speed / follow_rate (4.7 m at 120 km/h), which is what made the car shrink at speed.
	global_position += target.velocity * dt
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_rate * dt))
	look_at(_look_point(), Vector3.UP)

	var ratio := clampf(target.state.speed() / target.spec.max_speed, 0.0, 1.0)
	_fov_v = lerpf(_fov_v, chase_fov(ratio), 1.0 - exp(-3.0 * dt))
	var vp := get_viewport().get_visible_rect().size
	fov = ScreenFit.fov_for_aspect(_fov_v, vp.x / maxf(vp.y, 1.0))   # squarer screens (opened foldables): keep the side view
	_tall = ScreenFit.tall_bias(vp.x / maxf(vp.y, 1.0))


## Where the bonnet camera sits, in the car's local frame (front is -Z): over the bonnet, 0.7 m behind
## the nose, at about a driver's eye height (eye_height per car, measured with tools/car_profile.gd so it
## clears each body's bonnet). The bonnet stays in the bottom of the picture like a real bonnet cam.
static func hood_offset(spec: CarSpec) -> Vector3:
	# Look over the kart's steering hoop. Its nose is below the old sightline.
	if spec.car_id == "kart":
		return Vector3(0.0, spec.eye_height, -0.015)
	return Vector3(0.0, spec.eye_height, -(spec.length * 0.5 - spec.eye_back))


func _hood_view(dt: float) -> void:
	var frame := target.global_transform
	var horizon := frame.basis.y
	if target.spec.two_wheeler:
		# Move the eye with the helmet. Keep most of the horizon level.
		frame = target.body_transform()
		horizon = target.visual_root.global_basis.y
		if not steady:
			horizon = horizon.rotated(frame.basis.z, target.state.lean_angle * 0.10)
	var fwd := -frame.basis.z
	# Lean the view a little into the slide so the road stays on screen while the nose points away.
	var vel := target.velocity
	if vel.length() > 3.0 and target.state.drift_state != CarState.Drift.GRIP:
		fwd = fwd.lerp(vel.normalized(), 0.3).normalized()
	_dir = Vector3(fwd.x, 0.0, fwd.z).normalized()
	global_position = frame * hood_offset(target.spec)
	look_at(global_position + fwd * 12.0 - horizon * 0.35, horizon)
	var ratio := clampf(target.state.speed() / target.spec.max_speed, 0.0, 1.0)
	_fov_v = lerpf(_fov_v, lerpf(fov_min + 8.0, fov_max + 6.0, ratio), 1.0 - exp(-3.0 * dt))
	var vp := get_viewport().get_visible_rect().size
	fov = ScreenFit.fov_for_aspect(_fov_v, vp.x / maxf(vp.y, 1.0))


func _reset_aim() -> void:
	_aim = Vector2.ZERO
	_previous_speed = target.state.speed() if target != null else 0.0


## Look into the bend and dip under braking. Use measured acceleration so
## coasting, automatic braking and touch controls all give the same response.
## Keep the horizon level and the chase distance unchanged.
func _update_aim(dt: float) -> void:
	if steady or hood or orbit_deg != 0.0 or dt <= 0.0:
		_reset_aim()
		return
	var speed := target.state.speed()
	var accel := (speed - _previous_speed) / dt
	_previous_speed = speed
	var turn := -target.state.yaw_rate * target.state.v_fwd
	var offset := Vector2(clampf(turn * 0.034, -0.46, 0.46), clampf(accel * 0.013, -0.16, 0.085))
	offset *= smoothstep(2.0, 10.0, target.state.v_fwd)
	_aim = _aim.lerp(offset, 1.0 - exp(-5.5 * dt))


func _desired_position() -> Vector3:
	var arm := chase_arm()
	return target.global_position - _dir.rotated(Vector3.UP, deg_to_rad(orbit_deg)) * arm.x + Vector3.UP * (arm.y + 0.9 * _tall)


func _look_point() -> Vector3:
	if orbit_deg != 0.0:
		return target.global_position + Vector3.UP * 0.6
	var centre := target.global_position + _dir * look_ahead + Vector3.UP * (0.75 - 2.6 * _tall)
	return centre + _dir.cross(Vector3.UP) * _aim.x + Vector3.UP * _aim.y
