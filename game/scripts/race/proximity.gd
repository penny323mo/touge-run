class_name Proximity
extends RefCounted
## Local vehicle coordinates. +x is right and +z is behind the listener.
## One closest visible vehicle per sector, independent of racing-line progress.
const HEIGHT := 2.5
const REAR := 12.0
const SIDE := 6.0
const FRONT := 3.0
const LOOK_AHEAD := 42.0
const WATCH_S := 1.85

# Pixel bounds of a single closing car. No screen-space direction advice.
var closing_at := Vector2.ZERO
var half_span := 0.0
var closing_s := 0.0

var _cars := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]


func clear() -> void:
	_cars.fill(Vector2.ZERO)
	closing_s = 0.0


## This is time to reach the other bumper at the current closing speed.
## A safe adjacent lane, an opening gap or a car already alongside has no cue.
static func catch_time(bumpers: float, closing: float, gap: float, until_flag: float = INF) -> float:
	if closing < 3.5 or bumpers < 0.85 or bumpers > LOOK_AHEAD or gap > 0.66:
		return 0.0
	var t := bumpers / closing
	return t if t <= WATCH_S and t < until_flag else 0.0


func watch(camera: Camera3D, player: ArcadeCar, road: TrackPath, i: int, entry: Dictionary, ahead: float, finish_s: float) -> void:
	if ahead < 4.0 or ahead > LOOK_AHEAD + 6.0 or entry.passed or entry.hit:
		return
	var delta := player.global_position - road.positions[i]
	var across := absf(delta.dot(road.right(i)) - float(entry.lat))
	var gap := across - (player.spec.width + float(entry.width)) * 0.5
	var forward := road.forward(i)
	var along := delta.dot(forward)
	var speed := player.velocity.dot(forward)
	var to_rear := ahead - along - (player.spec.length + float(entry.length)) * 0.5
	# Use the same constant-speed estimate for the flag and the bumper.
	# Include the distance travelled between centreline samples.
	var until_flag := (finish_s - road.distance_at(i) - along) / maxf(speed, 0.001)
	var t := catch_time(to_rear, speed - float(entry.v), gap, until_flag)
	if t <= 0.0 or (closing_s > 0.0 and t >= closing_s):
		return
	var xf := (entry.node as Node3D).global_transform
	var target := xf * Vector3(0.0, 0.78, float(entry.length) * 0.49)
	if camera.is_position_behind(target) or camera.global_basis.z.dot(xf.basis.z) < 0.65:
		return
	# Do not project the cue through a bank, crest, or the inside rail of a hairpin.
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, target)
	ray.exclude = [player.get_rid()]
	if not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return
	var edge := camera.global_basis.x * (float(entry.width) * 0.5)
	closing_at = camera.unproject_position(target)
	half_span = absf(camera.unproject_position(target + edge).x - closing_at.x)
	closing_s = t


func include(offset: Vector3) -> void:
	if absf(offset.y) > HEIGHT or absf(offset.x) > SIDE or offset.z < -FRONT or offset.z > REAR:
		return
	var side := int(signf(offset.x)) if absf(offset.x) > 0.85 else 0
	if side == 0 and offset.z < 1.0:
		return
	var now := Vector2(offset.x, offset.z)
	var old := at(side)
	if old == Vector2.ZERO or now.length_squared() < old.length_squared():
		_cars[side + 1] = now


func at(side: int) -> Vector2:
	return _cars[side + 1]


func snapshot() -> Array:
	var result := []
	for i in 3:
		var p: Vector2 = _cars[i]
		if p != Vector2.ZERO:
			result.append({"side": i - 1, "right_m": snappedf(p.x, 0.01), "behind_m": snappedf(p.y, 0.01)})
	return result
