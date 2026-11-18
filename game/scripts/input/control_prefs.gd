class_name ControlPrefs
extends RefCounted
## Player control options (pause menu -> CONTROLS), kept in the save file:
##   tilt        steer by rolling the phone like a wheel (motion sensor) instead of / as well as the stick
##   tilt_level  how far the phone must be rolled for full lock (0 low .. 2 high sensitivity)
##   auto_gas    the accelerator is held for the player; BRAKE lifts it
##   auto_brake  the car brakes itself down to a speed the next bends can be taken at on grip
##   steer_assist  the car follows the road much more strongly by itself
## "Easy mode" is simply auto_gas + auto_brake + steer_assist together.

const TILT_LOCK_DEG: Array[float] = [38.0, 27.0, 18.0]
const TILT_NAMES: Array[String] = ["LOW", "MID", "HIGH"]
const TILT_DEADZONE_DEG := 1.5
const TILT_CURVE := 1.15
## Below this much gravity in the screen plane (m/s²) the phone is lying flat: no usable roll angle.
const TILT_MIN_PLANE_G := 2.5

static var tilt: bool = false
static var tilt_level: int = 1
static var auto_gas: bool = false
static var auto_brake: bool = false
## Steering assist level (Penny 2026-11-18: every assist must switch OFF and have a strength):
## 0 OFF  = none: no road following, no nose return, no corner braking, no anti-over-rotation
## 1 WEAK = a light road following (CarSpec.assist_strength)
## 2 MID    = between the two (Penny 2026-11-18: WEAK and STRONG were too far apart)
## 3 STRONG = strong road following, corner-entry speed shedding, anti-over-rotation, easier slides
static var steer_level: int = 2          ## default MID (Penny 2026-11-18)
## Drift assist: pushing the steering hard (or a brake tap while steering) starts a slide by itself.
## OFF: only the handbrake (or a car really sliding) starts one.
static var drift_assist: bool = true
## Steering sensitivity 0 LOW / 1 MID / 2 HIGH: stick curve, how fast the wheels turn, and how much
## lock is left at speed. (Above ~25 km/h the tyres' grip is what limits the turn, at every setting.)
static var steer_sense: int = 1
const LEVEL_NAMES: Array[String] = ["OFF", "WEAK", "MID", "STRONG"]
const STEER_LEVELS := 4
## MID: road following share, corner-entry shedding (m/s²), auto-drift steering threshold
const MID_ASSIST_STRENGTH := 0.35
const MID_CORNER_BRAKE := 4.0
const WEAK_CORNER_BRAKE := 2.0          ## corner-entry shedding (m/s²) per level: WEAK 2, MID 4, STRONG 10 (Penny 2026-11-18)
const MID_AUTO_DRIFT := 0.7
const SENSE_NAMES: Array[String] = ["LOW", "MID", "HIGH"]
const SENSE_CURVE: Array[float] = [1.6, 1.35, 1.0]          ## stick response exponent (> 1 = finer near the centre)
const SENSE_RESPONSE: Array[float] = [0.8, 1.0, 1.5]        ## x CarSpec.steering_response
const SENSE_HIGH_LOCK: Array[float] = [0.8, 1.0, 1.7]       ## x CarSpec.steering_limit_high_speed
static var _loaded: bool = false

## STEER ASSIST: STRONG (kept for the easy-mode switch and older code paths).
static var steer_assist: bool:
	get:
		return steer_level == 3
	set(v):
		steer_level = 3 if v else mini(steer_level, 2)


static func load_saved(force: bool = false) -> void:
	if _loaded and not force:
		return
	_loaded = true
	tilt = SaveService.option("tilt", false)
	tilt_level = clampi(SaveService.number("tilt_level", 1), 0, TILT_LOCK_DEG.size() - 1)
	auto_gas = SaveService.option("auto_gas", false)
	auto_brake = SaveService.option("auto_brake", false)
	var strong_before := SaveService.option("steer_assist", false)        # saves from before the levels
	# "steer_level" held 0..2 (OFF/WEAK/STRONG) before MID came in; "steer_lv" is 0..3
	var old := SaveService.number("steer_level", -1)
	var from_old := 3 if (old >= 2 or strong_before) else (old if old >= 0 else 2)    # nothing saved: MID
	steer_level = clampi(SaveService.number("steer_lv", from_old), 0, STEER_LEVELS - 1)
	drift_assist = SaveService.option("drift_assist", true)
	steer_sense = clampi(SaveService.number("steer_sense", 1), 0, 2)


static func save() -> void:
	SaveService.set_option("tilt", tilt)
	SaveService.set_number("tilt_level", tilt_level)
	SaveService.set_option("auto_gas", auto_gas)
	SaveService.set_option("auto_brake", auto_brake)
	SaveService.set_option("steer_assist", steer_assist)
	SaveService.set_number("steer_lv", steer_level)
	SaveService.set_option("drift_assist", drift_assist)
	SaveService.set_number("steer_sense", steer_sense)


## Only the phone-tilt options (online, review 2026-11-18 B139: the driving help is fixed for the race
## there, so saving everything would write the race's fixed help over the player's own choice).
static func save_tilt() -> void:
	SaveService.set_option("tilt", tilt)
	SaveService.set_number("tilt_level", tilt_level)


## Cornering budget (m/s², before the surface's grip factor) the automatic brake plans with: a safe
## grip line, slower than a good driver but never into the rail.
const AUTO_BRAKE_BUDGET := 8.5
## Share of the road's curvature the car follows by itself with steering assist on (normal: CarSpec.assist_strength).
const STEER_ASSIST_STRENGTH := 0.8
## Corner-entry speed shedding (m/s²) with steering assist on (normal: CarSpec.drift_corner_brake).
const STEER_ASSIST_CORNER_BRAKE := 10.0
## Steering past which a hard turn at speed starts a slide by itself, with steering assist on (normal: CarSpec.auto_drift_steer).
const STEER_ASSIST_AUTO_DRIFT := 0.62


## The player's assist settings on a car spec, from the car as built (`base`).
static func apply_to_spec(spec: CarSpec, base: CarSpec) -> void:
	match steer_level:
		0:
			spec.assist_strength = 0.0
			spec.drift_corner_brake = 0.0
			spec.auto_drift_steer = base.auto_drift_steer
		1:
			spec.assist_strength = base.assist_strength
			spec.drift_corner_brake = maxf(base.drift_corner_brake, WEAK_CORNER_BRAKE)
			spec.auto_drift_steer = base.auto_drift_steer
		2:
			spec.assist_strength = maxf(base.assist_strength, MID_ASSIST_STRENGTH)
			spec.drift_corner_brake = maxf(base.drift_corner_brake, MID_CORNER_BRAKE)
			spec.auto_drift_steer = minf(base.auto_drift_steer, MID_AUTO_DRIFT)
		_:
			spec.assist_strength = maxf(base.assist_strength, STEER_ASSIST_STRENGTH)
			spec.drift_corner_brake = maxf(base.drift_corner_brake, STEER_ASSIST_CORNER_BRAKE)
			spec.auto_drift_steer = minf(base.auto_drift_steer, STEER_ASSIST_AUTO_DRIFT)
	spec.auto_drift = drift_assist and base.auto_drift
	spec.steering_response = base.steering_response * SENSE_RESPONSE[steer_sense]
	spec.steering_limit_high_speed = minf(base.steering_limit_high_speed * SENSE_HIGH_LOCK[steer_sense], base.steering_limit)


## Steering assist button text (Loc key). Every level above OFF also slows the car before tight
## corners, with AUTO BRAKE off too (review 2026-11-18, B139): the label says so.
static func steer_label() -> String:
	if steer_level == 0:
		return "STEER ASSIST: OFF"
	return "STEER ASSIST: %s + corner slowing" % LEVEL_NAMES[steer_level]


static func easy() -> bool:
	return auto_gas and auto_brake and steer_assist


static func set_easy(on: bool) -> void:
	auto_gas = on
	auto_brake = on
	steer_assist = on


## The player's frame with the automatic brake applied: when the plan wants the car slowed, the
## brake goes on (never less than the player's own) and the accelerator comes off.
static func with_auto_brake(frame: VehicleInputFrame, plan_brake: float) -> VehicleInputFrame:
	if plan_brake > 0.0:
		frame.brake = maxf(frame.brake, plan_brake)
		frame.throttle = 0.0
	return frame


## Roll of the device in degrees (+ = turned clockwise, i.e. steering right) from the motion sensor's
## gravity reading in device axes (x = right edge, y = top edge of the upright phone).
## Works for either landscape side and for both sign conventions browsers use for the reading: the
## angle is taken between the gravity LINE and the device axis that is vertical on screen.
static func roll_deg(ax: float, ay: float, landscape: bool) -> float:
	if is_nan(ax) or is_nan(ay) or Vector2(ax, ay).length() < TILT_MIN_PLANE_G:
		return 0.0
	var phi := rad_to_deg(atan2(ay, ax)) - (0.0 if landscape else 90.0)
	return fposmod(phi + 90.0, 180.0) - 90.0


## Steering -1..+1 for a roll angle at a sensitivity level: small dead zone, full lock at the level's angle.
static func tilt_steer(deg: float, level: int) -> float:
	var lock := TILT_LOCK_DEG[clampi(level, 0, TILT_LOCK_DEG.size() - 1)]
	var v := clampf((absf(deg) - TILT_DEADZONE_DEG) / (lock - TILT_DEADZONE_DEG), 0.0, 1.0)
	return signf(deg) * pow(v, TILT_CURVE)


## Parses the web shell's "state,ax,ay,landscape" report. Returns {state, deg}.
static func parse_report(packed: String) -> Dictionary:
	var parts := packed.split(",")
	if parts.size() < 4:
		return {"state": "unsupported" if packed == "" else parts[0], "deg": 0.0}
	return {"state": parts[0], "deg": roll_deg(parts[1].to_float(), parts[2].to_float(), parts[3] == "1")}


## Status line for the controls panel (English key; empty when tilt is off).
static func status_text(state: String) -> String:
	if not tilt:
		return ""
	match state:
		"on": return "Tilt: active"
		"needs_tap": return "Tilt: tap the screen once to allow motion access"
		"denied": return "Tilt: access refused. Allow Motion & Orientation for this site, then reload"
		"waiting": return "Tilt: waiting for the sensor"
		_: return "Tilt: no motion sensor on this device"
