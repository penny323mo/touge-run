class_name CarCatalog
extends RefCounted
## Selectable cars. Each entry = base tuning (proto_a.tres) + overrides + look.
## Honest note: the three CONCEPT cars share one licensed body (different paint + handling);
## RETRO COUPE uses the in-house procedural body.

const BASE_SPEC := "res://game/resources/cars/proto_a.tres"

static func all() -> Array:
	return [
		{"id": "gt", "name": "CONCEPT GT", "tag": "Balanced all-rounder", "body": "concept", "paint": Color(0.55, 0.012, 0.02), "spec": {}},
		{"id": "drift", "name": "CONCEPT DRIFT", "tag": "Loose tail, big angles", "body": "concept", "paint": Color(0.78, 0.79, 0.82),
			"spec": {"drift_grip": 0.85, "drift_steer_gain": 1.75, "handbrake_effect": 1.8, "max_lateral_accel": 8.8, "engine_accel": 7.3,
				"drift_scrub": 0.09, "max_slip_angle_deg": 56.0}},
		{"id": "r", "name": "CONCEPT R", "tag": "Fastest, most grip", "body": "concept", "paint": Color(0.06, 0.065, 0.08),
			"spec": {"max_speed": 47.5, "engine_accel": 7.9, "max_lateral_accel": 11.0, "normal_grip": 11.0, "drift_grip": 1.45, "brake_force": 9.6}},
		{"id": "retro", "name": "RETRO COUPE", "tag": "Light and simple", "body": "retro", "paint": Color(0.84, 0.85, 0.88),
			"spec": {"length": 4.2, "width": 1.75, "wheelbase": 2.45, "wheel_radius": 0.32, "max_speed": 40.0, "engine_accel": 6.3,
				"steering_response": 2.6, "max_lateral_accel": 9.0, "drift_grip": 1.0}},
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
	return {"body": def["body"], "paint": def["paint"]}


## 0..1 bars for the menu.
static func stats(def: Dictionary) -> Dictionary:
	var s := make_spec(def)
	return {
		"SPEED": clampf((s.max_speed * 3.6 - 120.0) / 60.0, 0.05, 1.0),
		"ACCEL": clampf((s.engine_accel - 5.5) / 3.0, 0.05, 1.0),
		"GRIP": clampf((s.max_lateral_accel - 7.5) / 4.0, 0.05, 1.0),
		"DRIFT": clampf((1.7 - s.drift_grip) / 1.0, 0.05, 1.0),
	}
