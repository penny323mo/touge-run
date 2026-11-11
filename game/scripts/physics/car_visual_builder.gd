class_name CarVisualBuilder
extends RefCounted
## Procedural original coupe ("Proto A"): lofted low-poly body, glasshouse, wheels with arches,
## lamps, wing, contact shadow, headlight. Original design — no real-world badge or model copied.
## Also adds the collision shapes. Visual nodes never take part in collision.
## Final art (Blender source, per §5.1 / AC-016) is still M4; this is the interim first-pass look.

# Lower body stations front -> rear: [z, half_width, y_bottom, y_belt]
const BODY: Array = [
	[-2.10, 0.66, 0.36, 0.50],
	[-1.96, 0.80, 0.25, 0.555],
	[-1.30, 0.86, 0.20, 0.66],
	[-0.55, 0.875, 0.20, 0.80],
	[0.60, 0.875, 0.20, 0.83],
	[1.30, 0.865, 0.20, 0.87],
	[1.96, 0.82, 0.27, 0.86],
	[2.10, 0.72, 0.38, 0.80],
]
# Glasshouse stations: [z, half_width_base, y_base, half_width_top, y_top]
const CABIN: Array = [
	[-0.62, 0.78, 0.79, 0.76, 0.80],
	[0.02, 0.81, 0.81, 0.61, 1.225],
	[0.82, 0.81, 0.835, 0.61, 1.225],
	[1.52, 0.79, 0.865, 0.72, 0.875],
]


static func build(car: CharacterBody3D, spec: CarSpec) -> void:
	_collision(car, spec)
	var visual := Node3D.new()
	visual.name = "Visual"
	car.add_child(visual)

	var paint := _mat(Color(0.86, 0.87, 0.9), 0.32, 0.15)
	var lower := _mat(Color(0.07, 0.075, 0.085), 0.6, 0.0)
	var glass := _mat(Color(0.03, 0.045, 0.07), 0.08, 0.0)
	glass.metallic_specular = 0.9
	var rubber := _mat(Color(0.035, 0.035, 0.04), 0.9, 0.0)
	var rim := _mat(Color(0.72, 0.73, 0.76), 0.3, 0.6)
	var lamp := _emissive(Color(1.0, 0.94, 0.78), 2.2)
	var tail := _emissive(Color(0.95, 0.04, 0.03), 0.9)
	var accent := _mat(Color(0.05, 0.42, 0.5), 0.4, 0.1)
	car.set_meta("tail_material", tail)

	var body := Node3D.new()
	body.name = "Body"
	visual.add_child(body)
	body.add_child(_mesh("Shell", _loft_body(), paint))
	body.add_child(_mesh("Glass", _loft_cabin(), glass))
	body.add_child(_box(Vector3(1.2, 0.035, 0.84), Vector3(0, 1.238, 0.42), paint))          # roof panel
	body.add_child(_box(Vector3(1.6, 0.13, 0.1), Vector3(0, 0.3, -2.06), lower))              # front lip
	body.add_child(_box(Vector3(1.78, 0.14, 2.5), Vector3(0, 0.25, 0.0), lower))              # sills
	body.add_child(_box(Vector3(1.6, 0.16, 0.1), Vector3(0, 0.33, 2.06), lower))              # rear valance
	body.add_child(_box(Vector3(1.757, 0.05, 3.3), Vector3(0, 0.47, 0.0), accent))            # side stripe
	for sx: float in [-1.0, 1.0]:
		body.add_child(_box(Vector3(0.36, 0.085, 0.06), Vector3(sx * 0.5, 0.47, -2.085), lamp))  # headlamps
		body.add_child(_box(Vector3(0.1, 0.07, 0.16), Vector3(sx * 0.93, 0.86, -0.38), paint))   # mirrors
		body.add_child(_box(Vector3(0.05, 0.16, 0.05), Vector3(sx * 0.6, 0.93, 1.9), lower))     # wing stands
	body.add_child(_box(Vector3(1.34, 0.095, 0.05), Vector3(0, 0.71, 2.09), tail))            # full-width tail bar
	body.add_child(_box(Vector3(1.62, 0.035, 0.3), Vector3(0, 1.02, 1.93), paint))            # wing

	var wheels := Node3D.new()
	wheels.name = "Wheels"
	visual.add_child(wheels)
	var hx := spec.width * 0.5 - 0.1
	var hz := spec.wheelbase * 0.5
	var r := spec.wheel_radius
	for def: Array in [["FL", -1.0, -hz], ["FR", 1.0, -hz], ["RL", -1.0, hz], ["RR", 1.0, hz]]:
		var sx: float = def[1]
		var arch := MeshInstance3D.new()   # dark wheel-arch disc, body-fixed
		var am := CylinderMesh.new()
		am.top_radius = r + 0.085
		am.bottom_radius = r + 0.085
		am.height = 0.05
		am.radial_segments = 16
		arch.mesh = am
		arch.material_override = lower
		arch.rotation.z = PI * 0.5
		arch.position = Vector3(sx * (spec.width * 0.5 - 0.012), r + 0.02, def[2])
		body.add_child(arch)
		var pivot := Node3D.new()
		pivot.name = def[0]
		pivot.position = Vector3(sx * hx, r, def[2])
		wheels.add_child(pivot)
		var spin := Node3D.new()
		spin.name = "Spin"
		pivot.add_child(spin)
		var tire := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = 0.23
		cyl.radial_segments = 16
		cyl.rings = 1
		tire.mesh = cyl
		tire.material_override = rubber
		tire.rotation.z = PI * 0.5
		spin.add_child(tire)
		var disc := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = r * 0.66
		dm.bottom_radius = r * 0.66
		dm.height = 0.24
		dm.radial_segments = 10
		disc.mesh = dm
		disc.material_override = rim
		disc.rotation.z = PI * 0.5
		spin.add_child(disc)
		for k in 5:   # spokes (visible rotation cue)
			var spoke := _box(Vector3(0.245, r * 1.5, 0.05), Vector3.ZERO, rubber)
			spoke.rotation.x = TAU * k / 5.0 * 0.5
			spin.add_child(spoke)

	# Contact shadow (follows the road tilt with the visual root, not body roll).
	var blob := MeshInstance3D.new()
	blob.name = "ContactShadow"
	var q := QuadMesh.new()
	q.size = Vector2(spec.width * 1.55, spec.length * 1.3)
	blob.mesh = q
	blob.rotation.x = -PI * 0.5
	blob.position = Vector3(0, 0.035, 0.05)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://game/assets/shaders/blob_shadow.gdshader")
	blob.material_override = sm
	visual.add_child(blob)

	var beam := SpotLight3D.new()
	beam.name = "Headlight"
	beam.position = Vector3(0, 0.75, -1.9)
	beam.rotation_degrees = Vector3(-7.0, 0, 0)
	beam.spot_range = 46.0
	beam.spot_angle = 30.0
	beam.spot_attenuation = 0.8
	beam.light_energy = 5.0
	beam.light_color = Color(1.0, 0.95, 0.82)
	beam.shadow_enabled = false
	visual.add_child(beam)


static func _collision(car: CharacterBody3D, spec: CarSpec) -> void:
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


# ---------- lofting ----------
static func _ring_body(st: Array) -> PackedVector3Array:
	var z: float = st[0]
	var hw: float = st[1]
	var yb: float = st[2]
	var yt: float = st[3]
	var half: Array = [Vector2(hw * 0.86, yb), Vector2(hw, yb + 0.14), Vector2(hw, yt - 0.07), Vector2(hw * 0.94, yt)]
	return _ring(z, yb, yt + 0.022, half)


static func _ring_cabin(st: Array) -> PackedVector3Array:
	var half: Array = [Vector2(st[1], st[2]), Vector2(st[3], st[4])]
	return _ring(st[0], st[2], float(st[4]) + 0.012, half)


## Closed ring: bottom centre -> +X side going up -> top centre -> -X side going down.
static func _ring(z: float, y_bottom: float, y_top: float, half: Array) -> PackedVector3Array:
	var pts := PackedVector3Array()
	pts.append(Vector3(0, y_bottom, z))
	for p: Vector2 in half:
		pts.append(Vector3(p.x, p.y, z))
	pts.append(Vector3(0, y_top, z))
	for i in range(half.size() - 1, -1, -1):
		var p: Vector2 = half[i]
		pts.append(Vector3(-p.x, p.y, z))
	return pts


static func _loft(rings: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # faceted: intentional low-poly look
	for s in rings.size() - 1:
		var a: PackedVector3Array = rings[s]
		var b: PackedVector3Array = rings[s + 1]
		var n := a.size()
		for i in n:
			var j := (i + 1) % n
			for v: Vector3 in [a[i], b[i], a[j], a[j], b[i], b[j]]:
				st.add_vertex(v)
	_cap(st, rings[0], false)
	_cap(st, rings[rings.size() - 1], true)
	st.generate_normals()
	return st.commit()


static func _cap(st: SurfaceTool, ring: PackedVector3Array, rear: bool) -> void:
	var c := Vector3.ZERO
	for p in ring:
		c += p
	c /= ring.size()
	var n := ring.size()
	for i in n:
		var j := (i + 1) % n
		var tri: Array = [c, ring[j], ring[i]] if rear else [c, ring[i], ring[j]]
		for v: Vector3 in tri:
			st.add_vertex(v)


static func _loft_body() -> ArrayMesh:
	var rings: Array = []
	for s: Array in BODY:
		rings.append(_ring_body(s))
	return _loft(rings)


static func _loft_cabin() -> ArrayMesh:
	var rings: Array = []
	for s: Array in CABIN:
		rings.append(_ring_cabin(s))
	return _loft(rings)


# ---------- helpers ----------
static func _mat(c: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = roughness
	m.metallic = metallic
	return m


static func _emissive(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


static func _mesh(n: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	m.mesh = mesh
	m.material_override = mat
	return m


static func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	return m
