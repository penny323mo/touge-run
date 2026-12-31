class_name CarState
extends RefCounted
## Mutable planar dynamics state. Sign conventions:
##   heading / yaw_rate: + = counter-clockwise seen from above (turning LEFT); forward = -Z at heading 0.
##   v_lat: velocity along the car's right axis. slip angle beta = atan2(v_lat, v_fwd); + while sliding in a left turn.
##   steer_angle: + = wheels turned LEFT (note: VehicleInputFrame.steer + = RIGHT).

enum Drift { GRIP, INITIATING, DRIFTING, RECOVERY }

## Physics owns forward gears, reverse, revs and motorcycle roll.
## Classic cars retain their independent speed-based display.
var gear := 1
var rpm := 0.0
var shift_left := 0.0
var lean_angle := 0.0  ## radians, positive left
var front_brake := 0.0  ## m/s² at each contact patch on the motorcycle
var rear_brake := 0.0
var v_fwd: float = 0.0
var v_lat: float = 0.0
var yaw_rate: float = 0.0
var heading: float = 0.0
var steer_angle: float = 0.0
var drift_state: int = Drift.GRIP
var state_time: float = 0.0
var slip_angle: float = 0.0   ## rad, last computed
var grip_now: float = 0.0     ## 1/s, last applied (telemetry)
var low_slip_time: float = 0.0 ## s the slip angle has stayed under the exit threshold
var stopped_time: float = 0.0  ## s spent near standstill (gates reverse)
var boost_time: float = 0.0    ## s of drift-exit boost left


func reset(p_heading: float = 0.0) -> void:
	gear = 1
	rpm = 0.0
	shift_left = 0.0
	lean_angle = 0.0
	front_brake = 0.0
	rear_brake = 0.0
	v_fwd = 0.0
	v_lat = 0.0
	yaw_rate = 0.0
	heading = p_heading
	steer_angle = 0.0
	drift_state = Drift.GRIP
	state_time = 0.0
	slip_angle = 0.0
	grip_now = 0.0
	low_slip_time = 0.0
	stopped_time = 0.0
	boost_time = 0.0


func speed() -> float:
	return Vector2(v_fwd, v_lat).length()


func is_finite_state() -> bool:
	for v: float in [v_fwd, v_lat, yaw_rate, heading, steer_angle, rpm, shift_left, lean_angle, front_brake, rear_brake]:
		if is_nan(v) or is_inf(v):
			return false
	return true
