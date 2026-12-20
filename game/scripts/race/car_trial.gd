class_name CarTrial
extends RefCounted
## One continuous, flat, dry test. All cars follow the same line with the same
## steering controller. No scene, player preferences, ghost or record writes.
const HZ := 60
const DT := 1.0 / HZ
const STRAIGHT := 200.0
const SPLIT := 100.0
const RADIUS := 24.0
const HUNDRED := 100.0 / 3.6

var trace := PackedVector3Array()  # planar x, z and speed in m/s, at 60 Hz
var acceleration := 0.0
var sprint := 0.0
var hairpin := 0.0
var exit_kmh := 0.0
var braking := 0.0
var brake_tick := -1


static func course() -> TrackPath:
	return TrackPath.from_segments([["S", STRAIGHT, 0.0], ["R", RADIUS, 180.0, 0.0], ["S", STRAIGHT, 0.0]])


func _init(def: Dictionary) -> void:
	var spec := CarCatalog.make_spec(def)
	var road := course()
	var s := CarState.new()
	var pos := Vector2.ZERO
	var velocity := Vector2.ZERO
	var index := 0
	var pedals := VehicleInputFrame.new()
	# Apply the same safety margin to each car's actual grip and braking power.
	var corner_v2 := spec.max_lateral_accel * RADIUS * 0.84
	trace.append(Vector3.ZERO)
	for i in 30 * HZ:
		var v := velocity.length()
		index = road.nearest_index(Vector3(pos.x, 0, pos.y), index, 2, 3)
		var aim := road.positions[mini(index + 6, road.count() - 1)]
		var to := Vector2(aim.x, aim.z) - pos
		var error := wrapf(atan2(to.x, -to.y) + s.heading, -PI, PI)
		pedals.steer = clampf(error * 1.6, -0.55, 0.55)
		if brake_tick >= 0:
			pedals.throttle = 0.0
			pedals.brake = 1.0
		elif exit_kmh > 0:
			pedals.throttle = 1.0
			pedals.brake = 0.0
		else:
			var remaining := maxf(0.0, STRAIGHT + pos.y) if pos.x < RADIUS else 0.0
			var target := sqrt(corner_v2 + 2.0 * spec.brake_force * 0.86 * remaining)
			pedals.throttle = clampf((target - v) * 1.5, 0.0, 1.0)
			pedals.brake = clampf((v - target) * 2.0, 0.0, 1.0)

		velocity = CarDynamics.step_world_2d(s, spec, pedals, DT, velocity)
		var next_v := velocity.length()
		var previous := pos
		pos += velocity * DT
		if acceleration == 0 and next_v >= HUNDRED:
			acceleration = (i + inverse_lerp(v, next_v, HUNDRED)) * DT
		if sprint == 0 and -pos.y >= SPLIT:
			sprint = (i + inverse_lerp(previous.y, pos.y, -SPLIT)) * DT
		if exit_kmh == 0 and pos.x > RADIUS and pos.y >= -STRAIGHT:
			var fraction := inverse_lerp(previous.y, pos.y, -STRAIGHT)
			exit_kmh = lerpf(v, next_v, fraction) * 3.6
			hairpin = (i + fraction) * DT - sprint
		if brake_tick >= 0:
			braking += pos.distance_to(previous)
		elif exit_kmh > 0 and next_v >= HUNDRED:
			# Trim the last acceleration step at exactly 100, never compare
			# stopping distances from different speeds due to tick overshoot.
			pos = previous.lerp(pos, inverse_lerp(v, next_v, HUNDRED))
			velocity = velocity.normalized() * HUNDRED
			brake_tick = i + 1
		trace.append(Vector3(pos.x, pos.y, velocity.length()))
		if brake_tick >= 0 and s.v_fwd <= 0.0:
			break
