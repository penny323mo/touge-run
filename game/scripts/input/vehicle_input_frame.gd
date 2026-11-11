class_name VehicleInputFrame
extends RefCounted
## Unified per-physics-tick vehicle input contract (SPEC-M0-001 §4.1).
## Every input device (keyboard, touch, future gamepad) produces this; the car only consumes this.

var steer: float = 0.0     ## -1.0 = full left .. +1.0 = full right (unitless)
var throttle: float = 0.0  ## 0.0 .. 1.0
var brake: float = 0.0     ## 0.0 .. 1.0
var drift: bool = false    ## handbrake / drift held
var reset: bool = false    ## edge: true only on the tick the reset was requested
var pause: bool = false    ## edge: true only on the tick pause was requested
var frame_id: int = 0      ## monotonically increasing per sample


static func make(p_steer: float, p_throttle: float, p_brake: float, p_drift: bool = false) -> VehicleInputFrame:
	var f := VehicleInputFrame.new()
	f.steer = p_steer
	f.throttle = p_throttle
	f.brake = p_brake
	f.drift = p_drift
	return f.sanitized()


## Returns a copy with every field forced into its legal range (NaN/Inf -> 0).
func sanitized() -> VehicleInputFrame:
	var f := VehicleInputFrame.new()
	f.steer = _clean(steer, -1.0, 1.0)
	f.throttle = _clean(throttle, 0.0, 1.0)
	f.brake = _clean(brake, 0.0, 1.0)
	f.drift = drift
	f.reset = reset
	f.pause = pause
	f.frame_id = frame_id
	return f


func to_dict() -> Dictionary:
	return {
		"steer": steer, "throttle": throttle, "brake": brake,
		"drift": drift, "reset": reset, "pause": pause, "frame_id": frame_id,
	}


static func _clean(v: float, lo: float, hi: float) -> float:
	if is_nan(v) or is_inf(v):
		return 0.0
	return clampf(v, lo, hi)
