class_name CarCatalog
extends RefCounted
## Selectable cars. Each entry = base tuning (proto_a.tres) + overrides + look.
## Every entry has its own body: no recolours sold as separate cars (Penny, 2026-11-11).
## "concept" = licensed CC BY model; sedan / muscle = CC0 low-poly bodies (tools/prep_cars.gd);
## coupe / hyper / pod / racer = tools/build_concept_car.gd.

const BASE_SPEC := "res://game/resources/cars/proto_a.tres"
## Door lettering of the tofu hatch: "Mountain-road tofu shop (private use)". An invented shop.
const TOFU_DOOR_TEXT := "山道豆腐店（自家用）"

static func all() -> Array:
	return [
		{"id": "gt", "name": "CONCEPT GT", "tag": "Supercar: fastest, most grip", "body": "concept", "paint": Color(0.5, 0.035, 0.04),
			"spec": {"max_speed": 53.0, "engine_accel": 9.6, "max_lateral_accel": 13.0, "drift_grip": 2.7, "brake_force": 12.0}},
		{"id": "coupe", "name": "SPORT COUPE", "tag": "Balanced all-rounder", "body": "coupe", "paint": Color(0.74, 0.76, 0.8),
			"spec": {"length": 4.3, "width": 2.0, "wheelbase": 2.62, "wheel_radius": 0.46}},
		{"id": "muscle", "name": "V8 MUSCLE", "tag": "Slides early, big angles", "body": "muscle", "paint": Color(0.85, 0.62, 0.05),
			"spec": {"length": 4.6, "width": 2.02, "wheelbase": 2.72, "wheel_radius": 0.365,
				"drift_grip": 1.9, "drift_steer_gain": 1.8, "handbrake_effect": 1.8, "max_lateral_accel": 11.0,
				"drift_max_lateral_accel": 24.0, "engine_accel": 9.4, "auto_drift_steer": 0.5, "max_slip_angle_deg": 54.0}},
		{"id": "sedan", "name": "STREET SEDAN", "tag": "Light and easy", "body": "sedan", "paint": Color(0.1, 0.22, 0.55),
			"spec": {"length": 4.3, "width": 1.82, "wheelbase": 2.65, "wheel_radius": 0.28, "max_speed": 46.0, "engine_accel": 8.2,
				"steering_response": 2.6, "max_lateral_accel": 11.5, "drift_grip": 2.3}},
		# Homage to the downhill-tofu-delivery legend of mountain-pass racing fiction: an original CC0
		# compact body in a white / black two-tone with an invented shop name. No real marque, model
		# code, character or shop name from any existing work is used (Master Plan: no unlicensed material).
		{"id": "tofu", "name": "TOFU HATCH", "tag": "Light 80s hatch, born for the downhill", "body": "liftback", "paint": Color(0.8, 0.8, 0.77), "rim": Color(0.07, 0.07, 0.075),
			"two_tone": Color(0.03, 0.03, 0.035), "two_tone_split": 0.29, "door_text": TOFU_DOOR_TEXT,
			"spec": {"length": 4.2, "width": 1.63, "wheelbase": 2.4, "wheel_radius": 0.307, "max_speed": 47.5, "engine_accel": 8.6,
				"steering_response": 2.9, "max_lateral_accel": 12.6, "drift_grip": 2.0, "drift_steer_gain": 1.7}},
		# Concept bodies by Unity Fan (public domain / CC0) and a track car supplied by Penny: see licenses/LICENSE_LEDGER.md.
		{"id": "hyper", "name": "HYPER GT", "tag": "Wide and low: very fast, needs room", "body": "hyper", "paint": Color(0.04, 0.3, 0.2),
			"spec": {"length": 4.05, "width": 2.0, "wheelbase": 2.55, "wheel_radius": 0.38, "max_speed": 52.0, "engine_accel": 9.4,
				"max_lateral_accel": 12.6, "drift_grip": 2.5, "brake_force": 11.5}},
		{"id": "pod", "name": "AERO POD", "tag": "Narrow and nimble", "body": "pod", "paint": Color(0.08, 0.42, 0.5),
			"spec": {"length": 4.5, "width": 1.63, "wheelbase": 2.66, "wheel_radius": 0.40, "max_speed": 48.5, "engine_accel": 8.8,
				"steering_response": 2.8, "max_lateral_accel": 12.2, "drift_grip": 2.3}},
		{"id": "racer", "name": "TRACK RACER", "tag": "Big wing: grips hard, slides late", "body": "racer", "paint": Color(1, 1, 1),
			"spec": {"length": 4.4, "width": 2.0, "wheelbase": 2.57, "wheel_radius": 0.35, "max_speed": 51.5, "engine_accel": 9.3,
				"max_lateral_accel": 13.4, "drift_grip": 2.9, "brake_force": 12.5}},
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


static func look(def: Dictionary) -> Dictionary:
	var l := {"body": def["body"], "paint": def["paint"]}
	for k: String in ["two_tone", "two_tone_split", "door_text", "rim"]:
		if def.has(k):
			l[k] = def[k]
	return l


## 0..1 bars for the menu.
static func stats(def: Dictionary) -> Dictionary:
	var s := make_spec(def)
	return {
		"SPEED": clampf((s.max_speed * 3.6 - 140.0) / 60.0, 0.05, 1.0),
		"ACCEL": clampf((s.engine_accel - 7.5) / 2.6, 0.05, 1.0),
		"GRIP": clampf((s.max_lateral_accel - 10.0) / 4.0, 0.05, 1.0),
		"DRIFT": clampf((3.1 - s.drift_grip) / 1.3, 0.05, 1.0),
	}
