class_name CarVisualBuilder
extends RefCounted
## M0 placeholder car built from primitives (NOT final art — see AC-016). Adds collision shape too.

static func build(car: CharacterBody3D, spec: CarSpec) -> void:
	# Ground contact: two capsules lying along the car (rounded underside => contact normal equals the
	# road normal on slopes; a flat box bottom edge-contacts ramps and reads as a wall).
	# Side/wall contact: a box raised off the ground so it never touches the road surface.
	var cap_r := 0.35
	for side: float in [-1.0, 1.0]:
		var cc := CollisionShape3D.new()
		cc.name = "GroundCapsule%s" % ("L" if side < 0 else "R")
		var cap := CapsuleShape3D.new()
		cap.radius = cap_r
		cap.height = spec.length * 0.92
		cc.shape = cap
		cc.rotation = Vector3(PI * 0.5, 0, 0)
		cc.position = Vector3(side * (spec.width * 0.5 - cap_r - 0.05), cap_r, 0)
		car.add_child(cc)
	var col := CollisionShape3D.new()
	col.name = "BodyBox"
	var box := BoxShape3D.new()
	box.size = Vector3(spec.width, 0.75, spec.length)
	col.shape = box
	col.position = Vector3(0, 0.3 + 0.375, 0)
	car.add_child(col)

	var visual := Node3D.new()
	visual.name = "Visual"
	car.add_child(visual)

	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.85, 0.86, 0.9)
	paint.metallic = 0.3
	paint.roughness = 0.35
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.1, 0.14)
	glass.roughness = 0.1
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.05, 0.05)
	var rim := StandardMaterial3D.new()
	rim.albedo_color = Color(0.6, 0.6, 0.62)
	rim.metallic = 0.6
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1.0, 0.95, 0.8)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.95, 0.8)
	var tail := StandardMaterial3D.new()
	tail.albedo_color = Color(0.9, 0.05, 0.05)
	tail.emission_enabled = true
	tail.emission = Color(0.8, 0.0, 0.0)

	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0, 0.0, 0)
	visual.add_child(body)
	_box(body, Vector3(spec.width, 0.5, spec.length), Vector3(0, 0.6, 0), paint)
	_box(body, Vector3(spec.width * 0.86, 0.42, spec.length * 0.45), Vector3(0, 1.05, 0.25), glass)
	_box(body, Vector3(spec.width * 0.8, 0.05, spec.length * 0.4), Vector3(0, 1.28, 0.3), paint)
	_box(body, Vector3(0.38, 0.12, 0.05), Vector3(-0.6, 0.68, -spec.length * 0.5), lamp)
	_box(body, Vector3(0.38, 0.12, 0.05), Vector3(0.6, 0.68, -spec.length * 0.5), lamp)
	_box(body, Vector3(0.42, 0.12, 0.05), Vector3(-0.6, 0.72, spec.length * 0.5), tail)
	_box(body, Vector3(0.42, 0.12, 0.05), Vector3(0.6, 0.72, spec.length * 0.5), tail)

	var wheels := Node3D.new()
	wheels.name = "Wheels"
	visual.add_child(wheels)
	var hx := spec.width * 0.5 - 0.12
	var hz := spec.wheelbase * 0.5
	var r := spec.wheel_radius
	for def: Array in [["FL", -hx, -hz], ["FR", hx, -hz], ["RL", -hx, hz], ["RR", hx, hz]]:
		var pivot := Node3D.new()
		pivot.name = def[0]
		pivot.position = Vector3(def[1], r, def[2])
		wheels.add_child(pivot)
		var spin := Node3D.new()
		spin.name = "Spin"
		pivot.add_child(spin)
		var tire := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = 0.22
		cyl.radial_segments = 14
		cyl.rings = 1
		tire.mesh = cyl
		tire.material_override = black
		tire.rotation.z = PI * 0.5
		spin.add_child(tire)
		var hub := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, r * 1.1, 0.12)
		hub.mesh = bm
		hub.material_override = rim
		spin.add_child(hub)


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
