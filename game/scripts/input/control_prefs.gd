class_name ControlPrefs
extends RefCounted
## Player control options (pause menu -> CONTROLS), kept in the save file:
##   tilt        steer by rolling the phone like a wheel (motion sensor) instead of / as well as the stick
##   tilt_level  how far the phone must be rolled for full lock (0 low .. 2 high sensitivity)
##   auto_gas    the accelerator is held for the player; BRAKE lifts it
##   brake_level and steer_level are independent, from 0 (off) to 10.

const TILT_LOCK_DEG: Array[float] = [38.0, 27.0, 18.0]
const TILT_NAMES: Array[String] = ["LOW", "MID", "HIGH"]
const TILT_DEADZONE_DEG := 1.5
const TILT_CURVE := 1.15
## Below this much gravity in the screen plane (m/s²) the phone is lying flat: no usable roll angle.
const TILT_MIN_PLANE_G := 2.5

static var tilt: bool = false
static var tilt_level: int = 1
static var auto_gas: bool = false
static var corner_cues: bool = true
static var corner_feedback := true
static var racing_line: bool = true
const MAX_LEVEL := 10
const NORMAL_LEVEL := 5
const DEFAULT_STEER := 3
static var brake_level: int = 0:
	set(value):
		brake_level = clampi(value, 0, MAX_LEVEL)
static var steer_level: int = DEFAULT_STEER:
	set(value):
		steer_level = clampi(value, 0, MAX_LEVEL)
## Drift assist: pushing the steering hard (or a brake tap while steering) starts a slide by itself.
## OFF: only the handbrake (or a car really sliding) starts one.
static var drift_assist: bool = true
## Steering sensitivity 0 LOW / 1 MID / 2 HIGH: stick curve, how fast the wheels turn, and how much
## lock is left at speed. (Above ~25 km/h the tyres' grip is what limits the turn, at every setting.)
static var steer_sense: int = 1
## The old middle setting is the ceiling for steering and drift entry.
const MID_ASSIST_STRENGTH := 0.14
const MID_AUTO_DRIFT := 0.7
const SENSE_NAMES: Array[String] = ["LOW", "MID", "HIGH"]
const SENSE_CURVE: Array[float] = [1.6, 1.35, 1.0]          ## stick response exponent (> 1 = finer near the centre)
const SENSE_RESPONSE: Array[float] = [0.8, 1.0, 1.5]        ## x CarSpec.steering_response
const SENSE_HIGH_LOCK: Array[float] = [0.8, 1.0, 1.7]       ## x CarSpec.steering_limit_high_speed
static var _loaded: bool = false


static func load_saved(force: bool = false) -> void:
	if _loaded and not force:
		return
	_loaded = true
	tilt = SaveService.option("tilt", false)
	tilt_level = clampi(SaveService.number("tilt_level", 1), 0, TILT_LOCK_DEG.size() - 1)
	auto_gas = SaveService.option("auto_gas", false)
	corner_cues = SaveService.option("corner_cues", true)
	corner_feedback = SaveService.option("corner_feedback", true)
	# Keep the road clear for players who already turned off driving advice.
	racing_line = SaveService.option("racing_line", corner_cues)
	brake_level = SaveService.number("brake_level_10", MAX_LEVEL if SaveService.option("auto_brake", false) else 0)
	# steer_lv replaced the older steer_level when middle was introduced.
	# The old middle and strong choices both migrate to the new ceiling.
	var legacy := SaveService.number("steer_lv", -1)
	if legacy < 0:
		legacy = SaveService.number("steer_level", -1)
		if SaveService.option("steer_assist", false) or legacy >= 2:
			legacy = 3
		elif legacy < 0 and SaveService.number("steer_assist", -1) >= 0:
			legacy = 2
	var migrated: int = DEFAULT_STEER if legacy < 0 else [0, NORMAL_LEVEL, MAX_LEVEL, MAX_LEVEL][clampi(legacy, 0, 3)]
	steer_level = SaveService.number("steer_level_10", migrated)
	# A stored 7 was the reference feel. Leave explicit off and all other
	# positions intact. Mark new saves so a newly chosen 7 stays 7.
	if not SaveService.option("assist_midpoint_v2", false):
		if brake_level == 7:
			brake_level = NORMAL_LEVEL
		if steer_level == 7:
			steer_level = NORMAL_LEVEL
	drift_assist = SaveService.option("drift_assist", true)
	steer_sense = clampi(SaveService.number("steer_sense", 1), 0, 2)


static func save() -> void:
	SaveService.set_options({"tilt": tilt, "tilt_level": tilt_level, "auto_gas": auto_gas,
		"assist_midpoint_v2": true, "brake_level_10": brake_level, "steer_level_10": steer_level, "drift_assist": drift_assist,
		"corner_feedback": corner_feedback, "steer_sense": steer_sense, "corner_cues": corner_cues, "racing_line": racing_line})


## Only the phone-tilt options (online, review 2026-11-18 B139: the driving help is fixed for the race
## there, so saving everything would write the race's fixed help over the player's own choice).
static func save_tilt() -> void:
	SaveService.set_option("tilt", tilt)
	SaveService.set_number("tilt_level", tilt_level)


## Interpolate the actual gains, not the old, non-linear slider positions.
## The midpoint reproduces the old 7/10 profile, including drift onset.
static func gain(level: int, midpoint: float, maximum: float = 1.0) -> float:
	var x := clampi(level, 0, MAX_LEVEL)
	if x <= NORMAL_LEVEL:
		return midpoint * float(x) / NORMAL_LEVEL
	return lerpf(midpoint, maximum, float(x - NORMAL_LEVEL) / (MAX_LEVEL - NORMAL_LEVEL))


static func apply_to_spec(spec: CarSpec, base: CarSpec) -> void:
	var ceiling := maxf(base.assist_strength, MID_ASSIST_STRENGTH)
	spec.assist_strength = gain(steer_level, lerpf(base.assist_strength, ceiling, 0.4), ceiling)
	spec.auto_drift_steer = lerpf(base.auto_drift_steer, minf(base.auto_drift_steer, MID_AUTO_DRIFT), gain(steer_level, 0.4))
	spec.drift_corner_brake = 0.0
	spec.auto_drift = drift_assist and base.auto_drift
	spec.steering_response = base.steering_response * SENSE_RESPONSE[steer_sense]
	spec.steering_limit_high_speed = minf(base.steering_limit_high_speed * SENSE_HIGH_LOCK[steer_sense], base.steering_limit)


## A one-touch pair, deliberately independent of the player's throttle,
## handset, tilt, steering response and drift settings.
static func balanced() -> bool:
	return steer_level == NORMAL_LEVEL and brake_level == NORMAL_LEVEL


static func set_balanced() -> void:
	steer_level = NORMAL_LEVEL
	brake_level = NORMAL_LEVEL


static func easy() -> bool:
	return auto_gas and brake_level == MAX_LEVEL and steer_level == MAX_LEVEL


static func set_easy(on: bool) -> void:
	auto_gas = on
	brake_level = MAX_LEVEL if on else 0
	steer_level = MAX_LEVEL if on else 0


## Keep the driver's own brake demand and leave handbrake entries alone.
const NORMAL_LIFT := 0.71
const NORMAL_BRAKE := 0.34


static func with_auto_brake(frame: VehicleInputFrame, plan: VehicleInputFrame, level: int = brake_level) -> VehicleInputFrame:
	if level <= 0 or frame.drift or frame.reset:
		return frame
	frame.throttle -= maxf(0.0, frame.throttle - plan.throttle) * gain(level, NORMAL_LIFT)
	frame.brake = maxf(frame.brake, plan.brake * gain(level, NORMAL_BRAKE))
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
