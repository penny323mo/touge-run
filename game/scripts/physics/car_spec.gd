class_name CarSpec
extends Resource
## Data-driven car tuning (Master Plan §4.8). SI units. No tuning constants live in controller code.
## Every change must be logged in docs/tuning/ with before/after values and feel notes.

@export var car_id: String = "proto_a"
@export var display_name: String = "Proto A"

@export_group("Body")
@export var mass_estimate: float = 1150.0          ## kg including rider. Legacy cars use authored acceleration directly.
@export var length: float = 4.2                    ## m
@export var width: float = 1.75                    ## m
@export var wheelbase: float = 2.45                ## m
@export var wheel_radius: float = 0.32             ## m
@export var eye_height: float = 1.1                 ## m above the ground: bonnet camera height (just over this body's bonnet)
@export var eye_back: float = 0.7                   ## m behind the nose: bonnet camera position

@export_group("Longitudinal")
@export var max_speed: float = 50.0                ## m/s (180 km/h)
@export var engine_accel: float = 9.0              ## m/s² at standstill, scaled by acceleration_curve
@export var acceleration_curve: Curve              ## x = speed/max_speed (0..1), y = multiplier
@export var brake_force: float = 11.0               ## m/s² max service-brake deceleration
@export var reverse_accel: float = 3.0             ## m/s²
@export var reverse_max_speed: float = 6.0         ## m/s
@export var drag: float = 0.0012                   ## 1/m  (a = drag · v²)
@export var rolling_resistance: float = 0.15       ## m/s²
@export var overspeed_cap: float = 1.15            ## hard cap = max_speed · overspeed_cap (downhill)

@export_group("Competition drivetrain")
## An empty transmission selects the classic acceleration curve.
@export var wheel_kw := 0.0                        ## effective power at the wheels in kW
@export var transmission := PackedFloat32Array()  ## m/s at the redline, indexed from first gear
@export var redline_rpm := 8000.0
@export var idle_rpm := 900.0
@export var shift_time := .07                     ## s of reduced drive per shift
@export var steering_reference := 0.0            ## m/s at high-speed steering lock, zero follows max_speed
@export var trail_reserve := 0.40                   ## fraction of braking available at peak corner load
@export var rack_gain := 0.0                     ## partial-lock steering gain in tight, slow turns
@export var aero_grip := 0.0                      ## additional lateral m/s² at 200 km/h
@export var aero_brake := 0.0                     ## additional brake m/s² at 200 km/h
@export var engine_braking := 0.0                 ## m/s² on lift at the shift point
@export var can_drift := true                     ## includes manual entry, excess slip and exit boost
@export var two_wheeler := false
@export var lean_rate := 0.0                      ## radians/s, includes rider movement
@export var lean_limit := 0.0                     ## radians with the machine and rider together
@export var corner_drag := 0.0                    ## m/s² at full lateral load, e.g. a locked kart axle


var power_w_kg: float:
	get:
		return wheel_kw * 1000.0 / mass_estimate if mass_estimate > 0.0 else 0.0


@export_group("Steering")
@export var steering_response: float = 2.2         ## rad/s steer-angle slew rate
@export var steering_limit: float = 0.55           ## rad max steer angle at standstill
@export var steering_limit_high_speed: float = 0.14 ## rad max steer angle at max_speed
@export var yaw_response: float = 8.0              ## 1/s yaw-rate convergence
@export var max_yaw_rate: float = 2.6              ## rad/s absolute clamp (anti-spin)
@export var max_lateral_accel: float = 12.0         ## m/s² grip-mode cornering limit

@export var lift_turn_in: float = 0.14              ## extra cornering yaw when off the throttle (weight on the nose); 0 at full throttle
@export var brake_turn_in: float = 0.08             ## further extra while braking (trail braking)
@export_group("Grip")
@export var normal_grip: float = 9.0               ## 1/s slip-angle decay in GRIP
@export var drift_grip: float = 2.4                ## 1/s slip-angle decay in DRIFTING (full throttle)
@export var lift_off_grip_multiplier: float = 1.4  ## grip multiplier at zero throttle while drifting
@export var countersteer_grip_gain: float = 2.5    ## extra grip multiplier per unit of countersteer
@export var grip_scrub: float = 0.04               ## speed fraction lost per rad of slip decayed (grip)
@export var drift_scrub: float = 0.035              ## speed fraction lost per rad of slip decayed (drift)

@export_group("Drift")
@export var handbrake_effect: float = 1.4          ## rad/s yaw kick when initiating
@export var handbrake_decel: float = 3.0           ## m/s² while handbrake held
@export var drift_min_speed: float = 11.0          ## m/s (≈40 km/h) to start a drift
@export var drift_steer_gain: float = 1.6          ## yaw target multiplier while drifting
@export var drift_max_lateral_accel: float = 22.0  ## m/s² cap on yaw·speed while drifting
@export var drift_enter_angle_deg: float = 8.0
@export var drift_exit_angle_deg: float = 4.0
@export var max_slip_angle_deg: float = 48.0       ## grip ramps back to normal near this (anti-spin)
@export var initiate_timeout: float = 0.6          ## s
@export var recovery_time: float = 0.3            ## s grip blend drift -> normal

@export var auto_drift: bool = true                 ## pushing the steering hard at speed slides the car (no button needed)
@export var auto_drift_steer: float = 0.8           ## |steer| beyond which auto-drift starts (near full lock: a deliberate act)
@export var brake_drift_steer: float = 0.3          ## |steer| needed for a brake-tap drift entry
@export var release_steer: float = 0.12             ## |steer| below which a drift ends by itself

@export var drift_boost_accel: float = 1.6         ## engine multiplier during the exit boost earned by a held slide
@export var drift_boost_min_slide: float = 0.9      ## s of DRIFTING needed to earn a boost
@export var drift_boost_max_time: float = 1.5       ## s cap on one boost
@export_group("Assist")
@export var drift_corner_brake: float = 0.0         ## m/s² the corner-entry assist may shed (0 = off: the player brakes)
@export var assist_strength: float = 0.025           ## 0..1 share of the road's curvature the car follows by itself; baseline for the old level 5

@export_group("Collision")
@export var wall_contact_gap: float = 0.32          ## s clear of inward impulses before a fresh strike
@export var wall_friction: float = 0.72            ## speed loss factor per (impact speed / speed)
@export var wall_scrape: float = 2.8               ## 1/s speed decay while grinding along a wall (rail riding costs dearly)
@export var wall_yaw_damping: float = 0.5          ## yaw-rate multiplier on wall hit
@export var wall_align_rate: float = 2.4           ## rad/s the nose is deflected along a wall it is pressed into


const AERO_RATIO := 0.018  ## speed in m/s divided by 200 km/h
const AERO_CAP := 1.6


## Squared airspeed multiplier. The cap limits extrapolation beyond the fastest setup.
func aero_factor(speed: float) -> float:
	var fraction := clampf(speed * AERO_RATIO, 0.0, AERO_CAP)
	return fraction * fraction


func lateral_limit(speed: float) -> float:
	return max_lateral_accel + aero_grip * aero_factor(speed)


func service_limit(speed: float) -> float:
	return brake_force + aero_brake * aero_factor(speed)


func accel_multiplier(speed_ratio: float) -> float:
	var x := clampf(speed_ratio, 0.0, 1.0)
	if acceleration_curve != null:
		return maxf(acceleration_curve.sample_baked(x), 0.0)
	return maxf(1.0 - pow(x, 1.6), 0.0)
