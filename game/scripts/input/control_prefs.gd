class_name ControlPrefs
extends RefCounted
## Player control options (pause menu -> CONTROLS), kept in the save file:
##   tilt        steer by rolling the phone like a wheel (motion sensor) instead of / as well as the stick
##   tilt_level  how far the phone must be rolled for full lock (0 low .. 2 high sensitivity)
##   auto_gas    the accelerator is held for the player; BRAKE lifts it
##   mirrored    pedals on the left, steering stick on the right

const TILT_LOCK_DEG: Array[float] = [38.0, 27.0, 18.0]
const TILT_NAMES: Array[String] = ["LOW", "MID", "HIGH"]
const TILT_DEADZONE_DEG := 1.5
const TILT_CURVE := 1.15
## Below this much gravity in the screen plane (m/s²) the phone is lying flat: no usable roll angle.
const TILT_MIN_PLANE_G := 2.5

static var tilt: bool = false
static var tilt_level: int = 1
static var auto_gas: bool = false
static var mirrored: bool = false
static var _loaded: bool = false


static func load_saved(force: bool = false) -> void:
	if _loaded and not force:
		return
	_loaded = true
	tilt = SaveService.option("tilt", false)
	tilt_level = clampi(SaveService.number("tilt_level", 1), 0, TILT_LOCK_DEG.size() - 1)
	auto_gas = SaveService.option("auto_gas", false)
	mirrored = SaveService.option("mirrored", false)


static func save() -> void:
	SaveService.set_option("tilt", tilt)
	SaveService.set_number("tilt_level", tilt_level)
	SaveService.set_option("auto_gas", auto_gas)
	SaveService.set_option("mirrored", mirrored)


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
