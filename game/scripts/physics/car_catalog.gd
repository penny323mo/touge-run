class_name CarCatalog
extends RefCounted
## Selectable cars. Each entry = base tuning (proto_a.tres) + overrides + look.
## Every entry has its own body: no recolours sold as separate cars (Penny, 2026-11-11).
## "concept" = licensed GT. Additional bodies are baked offline by tools/vehicles.

const BASE_SPEC := "res://game/resources/cars/proto_a.tres"
## Door lettering of the tofu hatch: "Mountain-road tofu shop (private use)". An invented shop.
const TOFU_DOOR_TEXT := "山道とうふ店（自家用）"

const VEHICLE_CLASS := {
	"sprint": "street", "roadster": "sport", "apex": "gt", "vector": "gt",
	"kart": "kart", "formula": "formula", "grandprix": "grandprix", "moto": "moto",
}


static func all() -> Array:
	return classics() + expansion()


static func class_id(id: String) -> String:
	return VEHICLE_CLASS.get(id, "classic")


## Shared translation key for car selection and side-by-side trials.
static func class_label(group: String) -> String:
	return "GRAND PRIX" if group == "grandprix" else group.to_upper()


## Speeds in the authored table are km/h, sim and planner speeds are m/s.
static func _bands(kmh: Array) -> PackedFloat32Array:
	var bands := PackedFloat32Array()
	for limit: float in kmh:
		bands.append(limit / 3.6)
	return bands


static func expansion() -> Array:
	return [
		{"id": "sprint", "name": "SPRINT RS", "tag": "Lift for the apex, feed in power on exit", "body": "sprint", "paint": Color(0.93, 0.31, 0.025),
			"spec": {"length": 3.86, "width": 1.76, "wheelbase": 2.46, "wheel_radius": 0.31, "eye_height": 1.27, "eye_back": 0.92,
				"mass_estimate": 1080, "wheel_kw": 97.2, "engine_accel": 5.2, "drag": 0.00049136, "max_speed": 198.0 / 3.6,
				"transmission": _bands([52, 89, 124, 159, 188, 211]), "redline_rpm": 7100, "idle_rpm": 950, "shift_time": 0.122,
				"engine_braking": 0.74, "steering_reference": 46, "steering_response": 2.82, "steering_limit": 0.55, "steering_limit_high_speed": 0.14,
				"yaw_response": 9.3, "max_lateral_accel": 10.9, "normal_grip": 9.6, "lift_turn_in": 0.255, "brake_turn_in": 0.04,
				"brake_force": 9.6, "trail_reserve": 0.64, "drift_grip": 2.85, "auto_drift_steer": 0.9}},
		{"id": "roadster", "name": "ROADSTER S", "tag": "Quick changes of direction, easy to rotate", "body": "roadster", "paint": Color(0.08, 0.41, 0.25),
			"spec": {"length": 3.94, "width": 1.79, "wheelbase": 2.32, "wheel_radius": 0.315, "eye_height": 1.02, "eye_back": 0.99,
				"mass_estimate": 1030, "wheel_kw": 150.38, "engine_accel": 7.65, "drag": 0.000447439, "max_speed": 242.0 / 3.6,
				"transmission": _bands([60, 97, 133, 173, 213, 255]), "redline_rpm": 8100, "idle_rpm": 1000, "shift_time": 0.091,
				"engine_braking": 0.93, "steering_reference": 47, "steering_response": 3.22, "steering_limit": 0.55, "steering_limit_high_speed": 0.12,
				"yaw_response": 10.8, "max_lateral_accel": 12.65, "normal_grip": 8.8, "lift_turn_in": 0.14, "brake_turn_in": 0.14,
				"brake_force": 11.25, "trail_reserve": 0.55, "drift_grip": 2.08, "drift_steer_gain": 1.68, "drift_boost_accel": 1.31, "auto_drift_steer": 0.77}},
		{"id": "apex", "name": "APEX GT", "tag": "Long nose, stable under heavy braking", "body": "apex", "paint": Color(0.72, 0.022, 0.029),
			"spec": {"length": 4.72, "width": 1.98, "wheelbase": 2.76, "wheel_radius": 0.34, "eye_height": 1.06, "eye_back": 1.25,
				"mass_estimate": 1320, "wheel_kw": 312.84, "engine_accel": 8.65, "drag": 0.000478915, "max_speed": 280.0 / 3.6,
				"transmission": _bands([76, 117, 157, 199, 243, 295]), "redline_rpm": 8200, "idle_rpm": 1250, "shift_time": 0.068,
				"engine_braking": 0.93, "steering_reference": 54, "steering_response": 2.52, "steering_limit": 0.6, "steering_limit_high_speed": 0.14,
				"yaw_response": 8.55, "max_lateral_accel": 14.4, "normal_grip": 11.7, "lift_turn_in": 0.1, "brake_turn_in": 0.025,
				"brake_force": 12.25, "aero_brake": 1.02, "aero_grip": 2.55, "rack_gain": 0.65, "can_drift": false}},
		{"id": "vector", "name": "VECTOR GT", "tag": "Short tail, quick turn-in on the brakes", "body": "vector", "paint": Color(0.08, 0.23, 0.8),
			"spec": {"length": 4.36, "width": 1.96, "wheelbase": 2.57, "wheel_radius": 0.338, "eye_height": 0.99, "eye_back": 0.9,
				"mass_estimate": 1160, "wheel_kw": 265.64, "engine_accel": 8.91, "drag": 0.000499032, "max_speed": 273.0 / 3.6,
				"transmission": _bands([72, 109, 146, 186, 231, 288]), "redline_rpm": 8800, "idle_rpm": 1300, "shift_time": 0.076,
				"engine_braking": 1.2, "steering_reference": 52, "steering_response": 3.16, "steering_limit": 0.57, "steering_limit_high_speed": 0.136,
				"yaw_response": 10.65, "max_lateral_accel": 14.15, "normal_grip": 10.3, "lift_turn_in": 0.15, "brake_turn_in": 0.18,
				"brake_force": 11.87, "aero_brake": 1.04, "aero_grip": 2.96, "rack_gain": 0.65, "can_drift": false}},
		{"id": "kart", "name": "KART 125", "tag": "Single gear, conserve momentum through bends", "body": "kart", "paint": Color(0.94, 0.59, 0.025),
			"spec": {"length": 1.93, "width": 1.38, "wheelbase": 1.05, "wheel_radius": 0.14, "eye_height": 0.78, "eye_back": 0.63,
				"mass_estimate": 172, "wheel_kw": 18.404, "engine_accel": 6.0, "drag": 0.002157247, "max_speed": 130.0 / 3.6,
				"transmission": _bands([140]), "redline_rpm": 14500, "idle_rpm": 2250, "shift_time": 0,
				"engine_braking": 1.27, "steering_reference": 35, "steering_response": 3.46, "steering_limit": 0.32, "steering_limit_high_speed": 0.074,
				"yaw_response": 13.6, "max_lateral_accel": 13.5, "normal_grip": 13.5, "lift_turn_in": 0.16, "brake_turn_in": 0.05,
				"brake_force": 9.93, "corner_drag": 1.19, "rack_gain": 0.65, "can_drift": false}},
		{"id": "formula", "name": "FORMULA R", "tag": "Downforce builds through fast corners", "body": "formula", "paint": Color(0.08, 0.58, 0.62),
			"spec": {"length": 4.86, "width": 1.87, "wheelbase": 2.91, "wheel_radius": 0.334, "eye_height": 0.95, "eye_back": 1.64,
				"mass_estimate": 674, "wheel_kw": 202.2, "engine_accel": 9.55, "drag": 0.0004968, "max_speed": 300.0 / 3.6,
				"transmission": _bands([81, 125, 168, 214, 258, 316]), "redline_rpm": 9200, "idle_rpm": 1750, "shift_time": 0.056,
				"engine_braking": 1.32, "steering_reference": 58, "steering_response": 3.09, "steering_limit": 0.632, "steering_limit_high_speed": 0.137,
				"yaw_response": 11.45, "max_lateral_accel": 14.65, "normal_grip": 12.7, "lift_turn_in": 0.09, "brake_turn_in": 0.056,
				"brake_force": 13.15, "aero_brake": 2.37, "aero_grip": 7.05, "rack_gain": 0.65, "can_drift": false}},
		{"id": "grandprix", "name": "GRAND PRIX", "tag": "High-speed aero, gentle throttle out of tight turns", "body": "grandprix", "paint": Color(0.42, 0.105, 0.74),
			"spec": {"length": 5.22, "width": 2.0, "wheelbase": 3.3, "wheel_radius": 0.36, "eye_height": 0.92, "eye_back": 1.81,
				"mass_estimate": 804, "wheel_kw": 594.96, "engine_accel": 12.25, "drag": 0.000824446, "max_speed": 345.0 / 3.6,
				"transmission": _bands([87, 132, 173, 209, 244, 281, 316, 365]), "redline_rpm": 13200, "idle_rpm": 3100, "shift_time": 0.043,
				"engine_braking": 1.64, "steering_reference": 61, "steering_response": 3.23, "steering_limit": 0.692, "steering_limit_high_speed": 0.144,
				"yaw_response": 12.25, "max_lateral_accel": 15.8, "normal_grip": 13.6, "lift_turn_in": 0.07, "brake_turn_in": 0.034,
				"brake_force": 14.85, "aero_brake": 9.75, "aero_grip": 14.15, "rack_gain": 0.65, "can_drift": false}},
		{"id": "moto", "name": "MOTO R", "tag": "Commit to the lean, straighten to brake", "body": "moto", "paint": Color(0.88, 0.86, 0.8),
			"spec": {"length": 2.09, "width": 0.76, "wheelbase": 1.43, "wheel_radius": 0.308, "eye_height": 1.17, "eye_back": 0.68,
				"mass_estimate": 263, "wheel_kw": 120.98, "engine_accel": 10.6, "drag": 0.000813648, "max_speed": 295.0 / 3.6,
				"transmission": _bands([112, 160, 202, 242, 276, 312]), "redline_rpm": 14400, "idle_rpm": 1690, "shift_time": 0.063,
				"engine_braking": 1.11, "steering_reference": 48, "steering_response": 3.22, "steering_limit": 0.36, "steering_limit_high_speed": 0.065,
				"yaw_response": 11.1, "max_lateral_accel": 13.06, "normal_grip": 10.5, "lift_turn_in": 0.055, "brake_turn_in": -0.09,
				"brake_force": 10.2, "trail_reserve": 0.68, "reverse_max_speed": 1.6, "reverse_accel": 1.35, "two_wheeler": true, "lean_rate": 3.4, "lean_limit": 0.948, "rack_gain": 0.65, "can_drift": false}},
	]


## Stable IDs and order for existing challenges, saved series and older packs.
static func classics() -> Array:
	return [
		{"id": "gt", "name": "CONCEPT GT", "tag": "Strong grip, quick on exit", "body": "concept", "paint": Color(0.62, 0.03, 0.035),
			"spec": {"eye_height": 1.07, "max_speed": 53.0, "engine_accel": 9.6, "max_lateral_accel": 13.0, "drift_grip": 2.7, "brake_force": 12.0}},
		{"id": "coupe", "name": "SPORT COUPE", "tag": "Balanced all-rounder", "body": "coupe", "paint": Color(0.88, 0.89, 0.9),
			"spec": {"eye_height": 1.32, "length": 4.3, "width": 2.0, "wheelbase": 2.62, "wheel_radius": 0.46}},
		{"id": "muscle", "name": "V8 MUSCLE", "tag": "Slides early, big angles", "body": "muscle", "paint": Color(0.9, 0.62, 0.03),
			"spec": {"eye_height": 1.28, "eye_back": 1.1, "length": 4.5, "width": 1.94, "wheelbase": 2.43, "wheel_radius": 0.42,
				"drift_grip": 1.9, "drift_steer_gain": 1.8, "handbrake_effect": 1.8, "max_lateral_accel": 11.0,
				"drift_max_lateral_accel": 24.0, "engine_accel": 9.4, "auto_drift_steer": 0.68, "max_slip_angle_deg": 54.0}},
		{"id": "sedan", "name": "STREET SEDAN", "tag": "Light and easy", "body": "sedan", "paint": Color(0.06, 0.2, 0.62),
			"spec": {"eye_height": 1.28, "eye_back": 1.0, "length": 4.4, "width": 1.9, "wheelbase": 2.47, "wheel_radius": 0.39, "max_speed": 46.0, "engine_accel": 8.2,
				"steering_response": 2.6, "max_lateral_accel": 11.5, "drift_grip": 2.3}},
		# Original two-tone liftback. The shop and lettering belong to our delivery car.
		{"id": "tofu", "name": "TOFU HATCH", "tag": "Light 80s hatch, born for the downhill", "body": "tofu", "paint": Color(0.84, 0.84, 0.81),
			"gloss": 0.46, "door_text": TOFU_DOOR_TEXT, "door_text_place": {"x": 0.816, "y": 0.659, "z": -0.238, "tilt": 0.0, "char": 0.072},
			"spec": {"eye_height": 1.09, "length": 4.2, "width": 1.68, "wheelbase": 2.37, "wheel_radius": 0.297, "max_speed": 47.5, "engine_accel": 8.6,
				"steering_response": 2.9, "max_lateral_accel": 12.6, "drift_grip": 2.0, "drift_steer_gain": 1.7}},
		# Track Racer stays out of the roster. See licenses/LICENSE_LEDGER.md.
		{"id": "hyper", "name": "HYPER GT", "tag": "Wide and low: very fast, needs room", "body": "hyper", "paint": Color(0.03, 0.42, 0.22),
			"spec": {"eye_height": 1.05, "length": 4.05, "width": 2.0, "wheelbase": 2.55, "wheel_radius": 0.38, "max_speed": 52.0, "engine_accel": 9.4,
				"max_lateral_accel": 12.6, "drift_grip": 2.5, "brake_force": 11.5}},
		{"id": "pod", "name": "AERO POD", "tag": "Narrow and nimble", "body": "pod", "paint": Color(0.03, 0.46, 0.56),
			"spec": {"eye_height": 1.32, "length": 4.5, "width": 1.63, "wheelbase": 2.66, "wheel_radius": 0.40, "max_speed": 48.5, "engine_accel": 8.8,
				"steering_response": 2.8, "max_lateral_accel": 12.2, "drift_grip": 2.3}},
		{"id": "liner", "name": "STREAMLINER", "tag": "Long wheelbase, start turning early", "body": "liner", "paint": Color(0.5, 0.52, 0.56),
			"spec": {"eye_height": 1.05, "length": 5.0, "width": 1.6, "wheelbase": 3.08, "wheel_radius": 0.29, "max_speed": 54.0, "engine_accel": 8.9,
				"steering_response": 2.0, "max_lateral_accel": 11.6, "drift_grip": 2.4, "brake_force": 11.0}},
	]


static func get_def(id: String) -> Dictionary:
	var pool := expansion() if VEHICLE_CLASS.has(id) else classics()
	for d: Dictionary in pool:
		if d["id"] == id:
			return d
	return classics()[0]


## Tuning for a car on a surface. grip < 1 (snow) scales cornering, braking and traction.
static func make_spec(def: Dictionary, grip: float = 1.0) -> CarSpec:
	var s := (load(BASE_SPEC) as CarSpec).duplicate() as CarSpec
	s.car_id = def["id"]
	s.display_name = def["name"]
	var o: Dictionary = def["spec"]
	for k: String in o:
		s.set(k, o[k])
	if not s.transmission.is_empty():
		s.acceleration_curve = null
	if not s.can_drift:
		s.auto_drift = false
		s.drift_boost_max_time = 0.0
		s.drift_corner_brake = 0.0
	if grip != 1.0:
		s.aero_grip *= grip
		s.aero_brake *= grip
		s.max_lateral_accel *= grip
		s.drift_max_lateral_accel *= grip
		s.normal_grip *= grip
		s.drift_grip *= lerpf(1.0, grip, 0.6)
		s.brake_force *= grip
		s.engine_accel *= lerpf(1.0, grip, 0.5)
	return s


## Colours each car can be ordered in (the first is the default): [name, colour].
const PAINTS: Dictionary = {
	"sprint": [["ORANGE", Color(0.93, 0.31, 0.025)], ["GREEN", Color(0.08, 0.41, 0.25)], ["GREY", Color(0.44, 0.48, 0.52)], ["RED", Color(0.72, 0.022, 0.029)], ["WHITE", Color(0.88, 0.86, 0.8)]],
	"roadster": [["GREEN", Color(0.08, 0.41, 0.25)], ["RED", Color(0.72, 0.022, 0.029)], ["BLUE", Color(0.08, 0.23, 0.8)], ["WHITE", Color(0.88, 0.86, 0.8)], ["GREY", Color(0.44, 0.48, 0.52)]],
	"apex": [["RED", Color(0.72, 0.022, 0.029)], ["YELLOW", Color(0.94, 0.59, 0.025)], ["GREY", Color(0.44, 0.48, 0.52)], ["BLUE", Color(0.08, 0.23, 0.8)], ["WHITE", Color(0.88, 0.86, 0.8)]],
	"vector": [["BLUE", Color(0.08, 0.23, 0.8)], ["GREEN", Color(0.08, 0.41, 0.25)], ["ORANGE", Color(0.93, 0.31, 0.025)], ["WHITE", Color(0.88, 0.86, 0.8)], ["BLACK", Color(0.04, 0.045, 0.05)]],
	"kart": [["YELLOW", Color(0.94, 0.59, 0.025)], ["RED", Color(0.72, 0.022, 0.029)], ["BLUE", Color(0.08, 0.23, 0.8)], ["GREEN", Color(0.08, 0.41, 0.25)], ["WHITE", Color(0.88, 0.86, 0.8)]],
	"formula": [["TEAL", Color(0.08, 0.58, 0.62)], ["RED", Color(0.72, 0.022, 0.029)], ["YELLOW", Color(0.94, 0.59, 0.025)], ["WHITE", Color(0.88, 0.86, 0.8)], ["BLUE", Color(0.08, 0.23, 0.8)]],
	"grandprix": [["PURPLE", Color(0.42, 0.105, 0.74)], ["BLUE", Color(0.08, 0.23, 0.8)], ["RED", Color(0.72, 0.022, 0.029)], ["ORANGE", Color(0.93, 0.31, 0.025)], ["BLACK", Color(0.04, 0.045, 0.05)]],
	"moto": [["WHITE", Color(0.88, 0.86, 0.8)], ["RED", Color(0.72, 0.022, 0.029)], ["GREEN", Color(0.08, 0.41, 0.25)], ["BLUE", Color(0.08, 0.23, 0.8)], ["BLACK", Color(0.04, 0.045, 0.05)]],
	"gt": [["RED", Color(0.62, 0.03, 0.035)], ["YELLOW", Color(0.9, 0.62, 0.02)], ["BLUE", Color(0.03, 0.16, 0.6)], ["WHITE", Color(0.86, 0.87, 0.88)], ["BLACK", Color(0.03, 0.03, 0.035)]],
	"coupe": [["WHITE", Color(0.88, 0.89, 0.9)], ["RED", Color(0.66, 0.04, 0.04)], ["BLUE", Color(0.04, 0.2, 0.62)], ["ORANGE", Color(0.9, 0.34, 0.02)], ["BLACK", Color(0.03, 0.03, 0.035)]],
	"muscle": [["YELLOW", Color(0.9, 0.62, 0.03)], ["RED", Color(0.62, 0.04, 0.03)], ["GREEN", Color(0.05, 0.36, 0.14)], ["BLACK", Color(0.03, 0.03, 0.035)], ["WHITE", Color(0.86, 0.87, 0.88)]],
	"sedan": [["BLUE", Color(0.06, 0.2, 0.62)], ["GREY", Color(0.55, 0.57, 0.6)], ["RED", Color(0.6, 0.04, 0.04)], ["GREEN", Color(0.05, 0.34, 0.2)], ["BLACK", Color(0.03, 0.03, 0.035)]],
	"tofu": [["WHITE", Color(0.84, 0.84, 0.81)], ["RED", Color(0.66, 0.05, 0.04)], ["YELLOW", Color(0.9, 0.66, 0.05)], ["BLUE", Color(0.08, 0.24, 0.6)], ["GREY", Color(0.52, 0.54, 0.57)]],
	"hyper": [["GREEN", Color(0.03, 0.42, 0.22)], ["ORANGE", Color(0.92, 0.36, 0.02)], ["PURPLE", Color(0.32, 0.06, 0.5)], ["GREY", Color(0.55, 0.57, 0.6)], ["BLACK", Color(0.03, 0.03, 0.035)]],
	"pod": [["TEAL", Color(0.03, 0.46, 0.56)], ["WHITE", Color(0.88, 0.89, 0.9)], ["PINK", Color(0.85, 0.12, 0.4)], ["YELLOW", Color(0.9, 0.66, 0.05)], ["BLACK", Color(0.03, 0.03, 0.035)]],
	"liner": [["GREY", Color(0.5, 0.52, 0.56)], ["RED", Color(0.66, 0.04, 0.04)], ["BLUE", Color(0.04, 0.2, 0.62)], ["YELLOW", Color(0.9, 0.66, 0.05)], ["BLACK", Color(0.03, 0.03, 0.035)]],
}


static func paints(id: String) -> Array:
	# Avoid building every car definition as an eager fallback on every menu draw.
	if PAINTS.has(id):
		return PAINTS[id]
	return [["", get_def(id)["paint"]]]


## The colour the player has chosen for this car (saved per car).
static func paint_index(id: String) -> int:
	return clampi(SaveService.number("paint_" + id, 0), 0, paints(id).size() - 1)


static func set_paint_index(id: String, i: int) -> bool:
	var change := {"paint_" + id: posmod(i, paints(id).size())}
	# Freeze the original preference before changing the colour. Both
	# values commit together, so swapping paint cannot switch the vinyl.
	if supports_livery(id):
		change["livery_" + id] = livery_enabled(id)
	return SaveService.set_options(change)


## `paint_i` < 0 = the car's default colour (rivals, traffic).
static func look(def: Dictionary, paint_i: int = -1) -> Dictionary:
	var l := {"body": def["body"], "paint": def["paint"] if paint_i < 0 else paints(def["id"])[clampi(paint_i, 0, paints(def["id"]).size() - 1)][1]}
	for k: String in ["two_tone", "two_tone_split", "door_text", "door_text_place", "rim", "gloss"]:
		if def.has(k):
			l[k] = def[k]
	return l


## A player's vinyl choice is local. Other drivers still use look()
## and are independent of this device’s paint and vinyl selections.
static func supports_livery(id: String) -> bool:
	return id not in ["tofu", "moto"] and preload("res://game/scripts/physics/concept_trim.gd").FLEET.has(id)


static func livery_enabled(id: String) -> bool:
	# Compute this default without writing an option into an old profile.
	return supports_livery(id) and SaveService.option("livery_" + id, paint_index(id) == 0)


static func player_look(def: Dictionary) -> Dictionary:
	var id := String(def["id"])
	var result := look(def, paint_index(id))
	result["livery"] = livery_enabled(id)
	return result


## One scale across the whole garage. Grip includes downforce at 100 km/h.
## Only cars with an actual drift state may display a drift bar.
static func stats(def: Dictionary) -> Dictionary:
	var s := make_spec(def)
	return {
		"SPEED": clampf((s.max_speed * 3.6 - 100.0) / 245.0, 0.05, 1.0),
		"ACCEL": clampf((s.engine_accel - 3.5) / 8.75, 0.05, 1.0),
		"GRIP": clampf((s.lateral_limit(100.0 / 3.6) - 9.0) / 10.4, 0.05, 1.0),
		"DRIFT": clampf((3.1 - s.drift_grip) / 1.3, 0.05, 1.0) if s.can_drift else 0.0,
	}
