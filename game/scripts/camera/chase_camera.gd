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

var target: ArcadeCar
## Dev/photo aid: rotates the camera around the car (degrees, 0 = behind). Not a gameplay feature.
var orbit_deg: float = 0.0
## Front view: the camera rides on the nose of the car and looks where the car points.
var hood: bool = false
var _dir: Vector3 = Vector3.FORWARD
var _fov_v: float = 58.0   ## designed vertical FOV before the screen-shape correction
## 0..1: how upright the screen is (0 = landscape, 1 = opened foldable held upright). The camera then
## sits higher and looks further down so the car rides above the touch controls instead of under them.
var _tall: float = 0.0


func snap_to_target() -> void:
	if target == null:
		return
	_dir = -target.global_transform.basis.z
	_dir.y = 0.0
	_dir = _dir.normalized()
	global_position = _desired_position()
	look_at(_look_point(), Vector3.UP)


func _physics_process(dt: float) -> void:
	if target == null:
		return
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
	_fov_v = lerpf(_fov_v, lerpf(fov_min, fov_max, ratio), 1.0 - exp(-3.0 * dt))
	var vp := get_viewport().get_visible_rect().size
	fov = ScreenFit.fov_for_aspect(_fov_v, vp.x / maxf(vp.y, 1.0))   # squarer screens (opened foldables): keep the side view
	_tall = ScreenFit.tall_bias(vp.x / maxf(vp.y, 1.0))


## Where the bonnet camera sits, in the car's local frame (front is -Z): over the bonnet, 0.7 m behind
## the nose, at about a driver's eye height (eye_height per car, measured with tools/car_profile.gd so it
## clears each body's bonnet). The bonnet stays in the bottom of the picture like a real bonnet cam.
static func hood_offset(spec: CarSpec) -> Vector3:
	return Vector3(0.0, spec.eye_height, -(spec.length * 0.5 - spec.eye_back))


func _hood_view(dt: float) -> void:
	var b := target.global_transform.basis
	var fwd := -b.z
	# Lean the view a little into the slide so the road stays on screen while the nose points away.
	var vel := target.velocity
	if vel.length() > 3.0 and target.state.drift_state != CarState.Drift.GRIP:
		fwd = fwd.lerp(vel.normalized(), 0.3).normalized()
	_dir = Vector3(fwd.x, 0.0, fwd.z).normalized()
	global_position = target.global_transform * hood_offset(target.spec)
	look_at(global_position + fwd * 12.0 - b.y * 0.35, b.y)
	var ratio := clampf(target.state.speed() / target.spec.max_speed, 0.0, 1.0)
	_fov_v = lerpf(_fov_v, lerpf(fov_min + 8.0, fov_max + 6.0, ratio), 1.0 - exp(-3.0 * dt))
	var vp := get_viewport().get_visible_rect().size
	fov = ScreenFit.fov_for_aspect(_fov_v, vp.x / maxf(vp.y, 1.0))


func _desired_position() -> Vector3:
	return target.global_position - _dir.rotated(Vector3.UP, deg_to_rad(orbit_deg)) * distance + Vector3.UP * (height + 0.9 * _tall)


func _look_point() -> Vector3:
	if orbit_deg != 0.0:
		return target.global_position + Vector3.UP * 0.6
	return target.global_position + _dir * look_ahead + Vector3.UP * (0.75 - 2.6 * _tall)
