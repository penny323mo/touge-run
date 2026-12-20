class_name CarCatalog
extends RefCounted
## Selectable cars. Each entry = base tuning (proto_a.tres) + overrides + look.
## Every entry has its own body: no recolours sold as separate cars (Penny, 2026-11-11).
## "concept" = licensed GT. The seven other bodies are built offline by tools/vehicles.

const BASE_SPEC := "res://game/resources/cars/proto_a.tres"
## Door lettering of the tofu hatch: "Mountain-road tofu shop (private use)". An invented shop.
const TOFU_DOOR_TEXT := "山道とうふ店（自家用）"

static func all() -> Array:
	return [
		{"id": "gt", "name": "CONCEPT GT", "tag": "Supercar: fastest, most grip", "body": "concept", "paint": Color(0.62, 0.03, 0.035),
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
		{"id": "liner", "name": "STREAMLINER", "tag": "Long and slippery: top speed king, slow to turn", "body": "liner", "paint": Color(0.5, 0.52, 0.56),
			"spec": {"eye_height": 1.05, "length": 5.0, "width": 1.6, "wheelbase": 3.08, "wheel_radius": 0.29, "max_speed": 54.0, "engine_accel": 8.9,
				"steering_response": 2.0, "max_lateral_accel": 11.6, "drift_grip": 2.4, "brake_force": 11.0}},
	]


static func get_def(id: String) -> Dictionary:
	for d: Dictionary in all():
		if d["id"] == id:
			return d
	return all()[0]


## Tuning for a car on a surface. grip < 1 (snow) scales cornering, braking and traction.
static func make_spec(def: Dictionary, grip: float = 1.0) -> CarSpec:
	var s := (load(BASE_SPEC) as CarSpec).duplicate() as CarSpec
	s.car_id = def["id"]
	s.display_name = def["name"]
	var o: Dictionary = def["spec"]
	for k: String in o:
		s.set(k, o[k])
	if grip != 1.0:
		s.max_lateral_accel *= grip
		s.drift_max_lateral_accel *= grip
		s.normal_grip *= grip
		s.drift_grip *= lerpf(1.0, grip, 0.6)
		s.brake_force *= grip
		s.engine_accel *= lerpf(1.0, grip, 0.5)
	return s


## Colours each car can be ordered in (the first is the default): [name, colour].
const PAINTS: Dictionary = {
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
	return PAINTS.get(id, [["", get_def(id)["paint"]]])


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
	return id != "tofu" and preload("res://game/scripts/physics/concept_trim.gd").FLEET.has(id)


static func livery_enabled(id: String) -> bool:
	# Compute this default without writing an option into an old profile.
	return supports_livery(id) and SaveService.option("livery_" + id, paint_index(id) == 0)


static func player_look(def: Dictionary) -> Dictionary:
	var id := String(def["id"])
	var result := look(def, paint_index(id))
	result["livery"] = livery_enabled(id)
	return result


## 0..1 bars for the menu.
static func stats(def: Dictionary) -> Dictionary:
	var s := make_spec(def)
	return {
		"SPEED": clampf((s.max_speed * 3.6 - 140.0) / 60.0, 0.05, 1.0),
		"ACCEL": clampf((s.engine_accel - 7.5) / 2.6, 0.05, 1.0),
		"GRIP": clampf((s.max_lateral_accel - 10.0) / 4.0, 0.05, 1.0),
		"DRIFT": clampf((3.1 - s.drift_grip) / 1.3, 0.05, 1.0),
	}
