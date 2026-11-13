class_name CarTelemetry
extends RefCounted
## Read-only snapshot (Master Plan §13.3). Units in field names.

var speed_kmh: float = 0.0
var forward_speed_mps: float = 0.0
var lateral_speed_mps: float = 0.0
var slip_angle_deg: float = 0.0
var yaw_rate: float = 0.0          ## rad/s, + = left
var on_ground: bool = false
var drift_state: String = "GRIP"
var position: Vector3 = Vector3.ZERO
var wall_hits: int = 0
var resets: int = 0
var boost: bool = false            ## drift-exit boost active


func to_dict() -> Dictionary:
	return {
		"speed_kmh": snappedf(speed_kmh, 0.01),
		"forward_speed_mps": snappedf(forward_speed_mps, 0.001),
		"lateral_speed_mps": snappedf(lateral_speed_mps, 0.001),
		"slip_angle_deg": snappedf(slip_angle_deg, 0.01),
		"yaw_rate": snappedf(yaw_rate, 0.001),
		"on_ground": on_ground,
		"drift_state": drift_state,
		"pos": [snappedf(position.x, 0.01), snappedf(position.y, 0.01), snappedf(position.z, 0.01)],
		"wall_hits": wall_hits,
		"resets": resets,
		"boost": boost,
	}
