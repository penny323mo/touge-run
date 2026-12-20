class_name Proximity
extends RefCounted
## Local vehicle coordinates. +x is right and +z is behind the listener.
## One closest visible vehicle per sector, independent of racing-line progress.
const HEIGHT := 2.5
const REAR := 12.0
const SIDE := 6.0
const FRONT := 3.0

var _cars := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]


func clear() -> void:
	_cars.fill(Vector2.ZERO)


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
