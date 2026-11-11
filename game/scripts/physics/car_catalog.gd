class_name CarCatalog
extends RefCounted
## Selectable cars. Each entry = base tuning (proto_a.tres) + overrides + look.
## Honest note: the three CONCEPT cars share one licensed body (different paint + handling);
## RETRO COUPE uses the in-house procedural body.

const BASE_SPEC := "res://game/resources/cars/proto_a.tres"

static func all() -> Array:
	return [
		{"id": "gt", "name": "CONCEPT GT", "tag": "Balanced all-rounder", "body": "concept", "paint": Color(0.5, 0.035, 0.04), "spec": {}},
		{"id": "drift", "name": "CONCEPT DRIFT", "tag": "Slides early, big angles", "body": "concept", "paint": Color(0.78, 0.79, 0.82),
			"spec": {"drift_grip": 1.9, "drift_steer_gain": 1.8, "handbrake_effect": 1.8, "max_lateral_accel": 11.0,
				"drift_max_lateral_accel": 24.0, "engine_accel": 9.2, "auto_drift_steer": 0.5, "max_slip_angle_deg": 54.0}},
		{"id": "r", "name": "CONCEPT R", "tag": "Fastest, most grip", "body": "concept", "paint": Color(0.06, 0.065, 0.08),
			"spec": {"max_speed": 54.0, "engine_accel": 9.8, "max_lateral_accel": 13.5, "normal_grip": 12.0, "drift_grip": 2.9,
				"brake_force": 12.5, "auto_drift_steer": 0.72}},
		{"id": "retro", "name": "RETRO COUPE", "tag": "Light and simple", "body": "retro", "paint": Color(0.84, 0.85, 0.88),
			"spec": {"length": 4.2, "width": 1.75, "wheelbase": 2.45, "wheel_radius": 0.32, "max_speed": 46.0, "engine_accel": 8.2,
				"steering_response": 2.6, "max_lateral_accel": 11.5, "drift_grip": 2.3}},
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
		"SPEED": clampf((s.max_speed * 3.6 - 140.0) / 60.0, 0.05, 1.0),
		"ACCEL": clampf((s.engine_accel - 7.5) / 2.6, 0.05, 1.0),
		"GRIP": clampf((s.max_lateral_accel - 10.0) / 4.0, 0.05, 1.0),
		"DRIFT": clampf((3.1 - s.drift_grip) / 1.3, 0.05, 1.0),
	}
