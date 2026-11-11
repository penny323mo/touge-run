class_name TestGroundBuilder
extends RefCounted
## M0 proving ground (NOT TRK-01). Flat area + oval road loop + ramp/hill + guard walls.
## World units = metres; road width 7 m matches the car spec scale (R-005).

const ROAD_WIDTH := 7.0
const SPAWN := Vector3(0, 0.05, 40)  # on the west straight, facing -Z


static func build(root: Node3D) -> void:
	var grass := _mat(Color(0.25, 0.36, 0.2))
	var asphalt := _mat(Color(0.17, 0.17, 0.19))
	var line := _mat(Color(0.95, 0.9, 0.6))
	var wall_mat := _mat(Color(0.75, 0.75, 0.78))
	var ramp_mat := _mat(Color(0.32, 0.3, 0.28))

	# Ground (collision).
	_static_box(root, "Ground", Vector3(500, 2, 500), Vector3(0, -1, 0), 0.0, 0.0, grass)

	# Oval road visuals: two 160 m straights joined by 40 m-radius semicircles (centre at x=40).
	var pts := PackedVector3Array()
	var r := 40.0
	for i in 33:
		var a := PI * float(i) / 32.0
		pts.append(Vector3(40 - r * cos(a), 0, -80 - r * sin(a)))  # north hairpin-ish
	for i in 33:
		var a := PI * float(i) / 32.0
		pts.append(Vector3(40 + r * cos(a), 0, 80 + r * sin(a)))   # south turn
	pts.append(pts[0])
	for i in pts.size() - 1:
		_road_segment(root, pts[i], pts[i + 1], asphalt, line)

	# Hill on the east straight (x=80): 7° up ramp z=-45..-15, plateau -15..15, 7° down ramp 15..45.
	var ang := deg_to_rad(7.0)
	var run := 30.0
	var h := run * tan(ang)
	var slope_len := run / cos(ang)
	_static_box(root, "RampUp", Vector3(ROAD_WIDTH + 2, 1.0, slope_len),
			Vector3(80, h * 0.5 - 0.5 * cos(ang), -30 + 0.5 * sin(ang)), -ang, 0.0, ramp_mat)
	_static_box(root, "Plateau", Vector3(ROAD_WIDTH + 2, 1.0, 30.2), Vector3(80, h - 0.5, 0), 0.0, 0.0, ramp_mat)
	_static_box(root, "RampDown", Vector3(ROAD_WIDTH + 2, 1.0, slope_len),
			Vector3(80, h * 0.5 - 0.5 * cos(ang), 30 - 0.5 * sin(ang)), ang, 0.0, ramp_mat)

	# Guard wall along the outside of the north turn + a test wall block beside the west straight.
	for i in range(4, 29, 3):
		var a := PI * float(i) / 32.0
		var p := Vector3(40 - (r + ROAD_WIDTH * 0.5 + 1.0) * cos(a), 0.5, -80 - (r + ROAD_WIDTH * 0.5 + 1.0) * sin(a))
		_static_box(root, "Rail%d" % i, Vector3(0.4, 1.0, 12.5), p, 0.0, -a + PI * 0.5 + PI * 0.5, wall_mat)
	_static_box(root, "TestWall", Vector3(1.0, 1.2, 40), Vector3(-9, 0.6, 0), 0.0, 0.0, wall_mat)
	# Perimeter walls.
	for d: Array in [[Vector3(0, 2, -240), Vector3(480, 4, 2)], [Vector3(0, 2, 240), Vector3(480, 4, 2)],
			[Vector3(-240, 2, 0), Vector3(2, 4, 480)], [Vector3(240, 2, 0), Vector3(2, 4, 480)]]:
		_static_box(root, "Perimeter", d[1], d[0], 0.0, 0.0, wall_mat)

	_trees(root)


static func _road_segment(root: Node3D, a: Vector3, b: Vector3, asphalt: Material, line: Material) -> void:
	var mid := (a + b) * 0.5
	var d := b - a
	var length := d.length() + 0.6
	var yaw := atan2(-d.x, -d.z)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(ROAD_WIDTH, 0.04, length)
	m.mesh = bm
	m.material_override = asphalt
	m.position = mid + Vector3(0, 0.02, 0)
	m.rotation.y = yaw
	root.add_child(m)
	var lm := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.15, 0.045, length * 0.5)
	lm.mesh = lb
	lm.material_override = line
	lm.position = mid + Vector3(0, 0.025, 0)
	lm.rotation.y = yaw
	root.add_child(lm)


static func _static_box(root: Node3D, n: String, size: Vector3, pos: Vector3, pitch: float, yaw: float, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.position = pos
	body.rotation = Vector3(pitch, yaw, 0)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	root.add_child(body)
	return body


static func _trees(root: Node3D) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.6
	cone.height = 6.0
	cone.radial_segments = 6
	cone.rings = 1
	mm.mesh = cone
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var xforms: Array[Transform3D] = []
	while xforms.size() < 300:
		var p := Vector3(rng.randf_range(-220, 220), 3.0, rng.randf_range(-220, 220))
		var dx := p.x - 40.0
		var inside := absf(dx) < 52.0 and absf(p.z) < 135.0
		if inside or (absf(p.x) < 14 and absf(p.z) < 30):
			continue
		var s := rng.randf_range(0.7, 1.4)
		xforms.append(Transform3D(Basis().scaled(Vector3(s, s, s)), p * Vector3(1, s, 1)))
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Trees"
	mmi.multimesh = mm
	mmi.material_override = _mat(Color(0.12, 0.26, 0.15))
	root.add_child(mmi)


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m
