class_name CarSpec
extends Resource
## Data-driven car tuning (Master Plan §4.8). SI units. No tuning constants live in controller code.
## Every change must be logged in docs/tuning/ with before/after values and feel notes.

@export var car_id: String = "proto_a"
@export var display_name: String = "Proto A"

@export_group("Body")
@export var mass_estimate: float = 1150.0          ## kg (informational in the arcade model)
@export var length: float = 4.2                    ## m
@export var width: float = 1.75                    ## m
@export var wheelbase: float = 2.45                ## m
@export var wheel_radius: float = 0.32             ## m

@export_group("Longitudinal")
@export var max_speed: float = 43.0                ## m/s (≈155 km/h)
@export var engine_accel: float = 7.0              ## m/s² at standstill, scaled by acceleration_curve
@export var acceleration_curve: Curve              ## x = speed/max_speed (0..1), y = multiplier
@export var brake_force: float = 8.5               ## m/s² max service-brake deceleration
@export var reverse_accel: float = 3.0             ## m/s²
@export var reverse_max_speed: float = 6.0         ## m/s
@export var drag: float = 0.0012                   ## 1/m  (a = drag · v²)
@export var rolling_resistance: float = 0.15       ## m/s²
@export var overspeed_cap: float = 1.15            ## hard cap = max_speed · overspeed_cap (downhill)

@export_group("Steering")
@export var steering_response: float = 2.2         ## rad/s steer-angle slew rate
@export var steering_limit: float = 0.55           ## rad max steer angle at standstill
@export var steering_limit_high_speed: float = 0.10 ## rad max steer angle at max_speed
@export var yaw_response: float = 8.0              ## 1/s yaw-rate convergence
@export var max_yaw_rate: float = 2.6              ## rad/s absolute clamp (anti-spin)
@export var max_lateral_accel: float = 9.5         ## m/s² grip-mode cornering limit

@export_group("Grip")
@export var normal_grip: float = 9.0               ## 1/s slip-angle decay in GRIP
@export var drift_grip: float = 1.1                ## 1/s slip-angle decay in DRIFTING (full throttle)
@export var lift_off_grip_multiplier: float = 1.8  ## grip multiplier at zero throttle while drifting
@export var countersteer_grip_gain: float = 2.5    ## extra grip multiplier per unit of countersteer
@export var grip_scrub: float = 0.06               ## speed fraction lost per rad of slip decayed (grip)
@export var drift_scrub: float = 0.12              ## speed fraction lost per rad of slip decayed (drift)

@export_group("Drift")
@export var handbrake_effect: float = 1.4          ## rad/s yaw kick when initiating
@export var handbrake_decel: float = 3.0           ## m/s² while handbrake held
@export var drift_min_speed: float = 11.0          ## m/s (≈40 km/h) to start a drift
@export var drift_steer_gain: float = 1.5          ## yaw target multiplier while drifting
@export var drift_max_lateral_accel: float = 15.0  ## m/s² cap on yaw·speed while drifting
@export var drift_enter_angle_deg: float = 8.0
@export var drift_exit_angle_deg: float = 4.0
@export var max_slip_angle_deg: float = 50.0       ## grip ramps back to normal near this (anti-spin)
@export var initiate_timeout: float = 0.6          ## s
@export var recovery_time: float = 0.45            ## s grip blend drift -> normal

@export_group("Collision")
@export var wall_friction: float = 0.35            ## speed loss factor per (impact speed / speed)
@export var wall_yaw_damping: float = 0.5          ## yaw-rate multiplier on wall hit
@export var wall_align_rate: float = 2.4           ## rad/s the nose is deflected along a wall it is pressed into


func accel_multiplier(speed_ratio: float) -> float:
	var x := clampf(speed_ratio, 0.0, 1.0)
	if acceleration_curve != null:
		return maxf(acceleration_curve.sample_baked(x), 0.0)
	return maxf(1.0 - pow(x, 1.6), 0.0)
