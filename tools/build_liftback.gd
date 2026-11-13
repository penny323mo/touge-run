extends SceneTree
## Builds an ORIGINAL low-poly body for the tofu car: a boxy 1980s three-door liftback (long flat bonnet,
## upright screen, sloping glass hatch, squared wheel arches, slab sides). Modelled here from cross
## sections; no third-party mesh, no badges, not a copy of any manufacturer's car.
## Wheels are the CC0 Quaternius wheels already converted in hatch.scn (see LICENSE_LEDGER).
##   godot --headless --path . --script tools/build_liftback.gd   ->  game/assets/models/cars/liftback.scn

const OUT := "res://game/assets/models/cars/liftback.scn"
const WHEELS_FROM := "res://game/assets/models/cars/hatch.scn"
const HALF_W := 0.815
const AXLE_Z := 1.2           # wheelbase 2.4
const WHEEL_X := 0.715
const FLOOR := 0.22
const Z0 := -2.10             # nose
const Z1 := 2.10              # tail

# side profile: [z, height of bonnet / roof / deck]
const TOP := [[-2.10, 0.66], [-2.02, 0.73], [-0.80, 0.88], [-0.20, 1.31], [0.55, 1.31], [1.72, 0.99], [2.06, 0.95], [2.10, 0.92]]
const BELT := [[-2.10, 0.60], [-0.80, 0.86], [2.10, 0.90]]
const WIDTH := [[-2.10, 0.90], [-1.85, 0.985], [-1.2, 1.0], [1.3, 1.0], [2.10, 0.94]]
const CABIN_FROM := -0.80
const CABIN_TO := 1.72

var st: Dictionary = {}       # material name -> SurfaceTool


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var stations: Array = [Z0, -2.02, -1.85, -0.80, -0.20, 0.55, CABIN_TO, 1.76, 2.06, Z1]
	for s: float in [-1.0, 1.0]:
		for dz: float in [-0.37, -0.31, -0.19, 0.19, 0.31, 0.37]:
			stations.append(s * AXLE_Z + dz)
	stations.sort()
	# skin
	for i in stations.size() - 1:
		var a := _ring(stations[i])
		var b := _ring(stations[i + 1])
		var zc: float = (float(stations[i]) + float(stations[i + 1])) * 0.5
		for k in a.size():
			var k2 := (k + 1) % a.size()
			_quad("White", a[k], a[k2], b[k2], b[k], Vector3(a[k].x + a[k2].x, a[k].y + a[k2].y - 1.4, 0).normalized() + Vector3(0, 0, 0.0001 * zc))
	_cap(_ring(Z0), Vector3(0, 0, -1))
	_cap(_ring(Z1), Vector3(0, 0, 1))
	# glass
	for sx: float in [-1.0, 1.0]:
		for span: Array in [[-0.66, -0.20], [-0.20, 0.20], [0.30, 0.55], [0.55, 1.30], [1.30, 1.52]]:   # split where the profile or the width changes slope: each piece must lie on one flat panel
			_side_window(sx, span[0], span[1])
	_top_glass(-0.74, -0.25)       # windscreen
	_top_glass(0.63, 1.64)         # hatch glass
	# front: rectangular lamps, grille slot, bumper
	for sx: float in [-1.0, 1.0]:
		_rect_z("Headlights", sx * 0.36, sx * 0.67, 0.50, 0.62, Z0 - 0.008, -1.0)
		_rect_z("TailLights", sx * 0.30, sx * 0.74, 0.68, 0.82, Z1 + 0.008, 1.0)
		_box("White", Vector3(sx * (HALF_W + 0.05), 0.93, -0.66), Vector3(0.12, 0.09, 0.07))     # mirrors
	_rect_z("Black", -0.33, 0.33, 0.50, 0.61, Z0 - 0.008, -1.0)
	_rect_z("Black", -0.27, 0.27, 0.68, 0.82, Z1 + 0.008, 1.0)
	_rect_z("Grey", -0.2, 0.2, 0.44, 0.56, Z1 + 0.009, 1.0)                                      # plate
	_box("Black", Vector3(0, 0.37, Z0 + 0.0), Vector3(1.50, 0.15, 0.12))
	_box("Black", Vector3(0, 0.40, Z1 - 0.0), Vector3(1.56, 0.15, 0.12))
	_box("Black", Vector3(0, 1.0, 1.70), Vector3(1.18, 0.03, 0.14))                              # hatch lip spoiler
	# dark liners so the squared arches read as openings
	for sz: float in [-1.0, 1.0]:
		_box("Black", Vector3(0, 0.44, sz * AXLE_Z), Vector3(1.2, 0.4, 0.7))

	var mesh := ArrayMesh.new()
	var tris := 0
	for nm: String in st:
		var tool: SurfaceTool = st[nm]
		tool.generate_normals()
		var m := StandardMaterial3D.new()
		m.resource_name = nm
		tool.set_material(m)
		tool.commit(mesh)
		tris += mesh.surface_get_array_len(mesh.get_surface_count() - 1) / 3

	var scene_root := Node3D.new()
	scene_root.name = "liftback"
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh
	scene_root.add_child(body)
	body.owner = scene_root
	var src := (load(WHEELS_FROM) as PackedScene).instantiate() as Node3D
	var wr := float(src.get_meta("wheel_radius"))
	for def: Array in [["FL", -1.0, -1.0], ["FR", 1.0, -1.0], ["RL", -1.0, 1.0], ["RR", 1.0, 1.0]]:
		var w := src.get_node(String(def[0])) as MeshInstance3D
		src.remove_child(w)
		w.owner = null
		w.position = Vector3(float(def[1]) * WHEEL_X, wr, float(def[2]) * AXLE_Z)
		scene_root.add_child(w)
		w.owner = scene_root
	src.free()
	scene_root.set_meta("wheelbase", AXLE_Z * 2.0)
	scene_root.set_meta("wheel_radius", wr)
	scene_root.set_meta("length", Z1 - Z0)
	scene_root.set_meta("width", HALF_W * 2.0)
	var ps := PackedScene.new()
	ps.pack(scene_root)
	var err := ResourceSaver.save(ps, OUT)
	print("%s  liftback  length %.2f  width %.2f  wheelbase %.2f  wheel r %.3f  tris %d  materials %s" % [
		"OK" if err == OK else "FAILED", Z1 - Z0, HALF_W * 2.0, AXLE_Z * 2.0, wr, tris, str(st.keys())])
	scene_root.free()
	quit(0 if err == OK else 1)


static func _lerp_keys(keys: Array, z: float) -> float:
	if z <= float(keys[0][0]):
		return keys[0][1]
	for i in keys.size() - 1:
		if z <= float(keys[i + 1][0]):
			var t := (z - float(keys[i][0])) / (float(keys[i + 1][0]) - float(keys[i][0]))
			return lerpf(keys[i][1], keys[i + 1][1], t)
	return keys[keys.size() - 1][1]


## Underside height: raised into a squared arch over each axle.
static func _bottom(z: float) -> float:
	var d := minf(absf(z + AXLE_Z), absf(z - AXLE_Z))
	if d <= 0.19:
		return 0.64
	if d <= 0.31:
		return lerpf(0.64, 0.50, (d - 0.19) / 0.12)
	if d <= 0.37:
		return lerpf(0.50, FLOOR, (d - 0.31) / 0.06)
	return FLOOR


## Half cross-section at z (x >= 0), bottom centre -> roof centre: 7 points.
static func _half(z: float) -> Array:
	var w := HALF_W * _lerp_keys(WIDTH, z)
	var top := _lerp_keys(TOP, z)
	var cabin := z > CABIN_FROM and z < CABIN_TO
	var belt := _lerp_keys(BELT, z) if cabin else top - 0.05
	belt = minf(belt, top - 0.02)
	var wr := w * 0.80 if cabin else w - 0.07
	var yb := _bottom(z)
	return [Vector3(0, yb, z), Vector3(w * 0.80, yb, z), Vector3(w * 0.975, minf(yb + 0.10, 0.60), z), Vector3(w, maxf(0.56, yb + 0.02), z),
		Vector3(w - 0.015, belt, z), Vector3(wr, top, z), Vector3(0, top + 0.015, z)]


## Closed ring of 12 points, counter-clockwise seen from the front (+x side first, bottom to top).
static func _ring(z: float) -> Array:
	var h := _half(z)
	var r: Array = []
	for p: Vector3 in h:
		r.append(p)
	for i in range(5, 0, -1):
		r.append(Vector3(-h[i].x, h[i].y, z))
	return r


func _tool(mat: String) -> SurfaceTool:
	if not st.has(mat):
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		st[mat] = t
	return st[mat]


## Quad a-b-c-d wound so its normal faces `out`.
func _quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 1e-9:
		n = (c - a).cross(d - a)
	var t := _tool(mat)
	# Godot front faces are clockwise: a, b, c has normal -(b-a)x(c-a)
	var pts := [a, b, c, a, c, d] if n.dot(out) < 0.0 else [a, c, b, a, d, c]
	for p: Vector3 in pts:
		t.add_vertex(p)


func _cap(ring: Array, out: Vector3) -> void:
	var c := Vector3.ZERO
	for p: Vector3 in ring:
		c += p
	c /= float(ring.size())
	for k in ring.size():
		_quad("White", c, ring[k], ring[(k + 1) % ring.size()], c, out)


func _side_window(sx: float, z0: float, z1: float) -> void:
	var a0 := _half(z0)
	var a1 := _half(z1)
	var out := Vector3(sx, 0.25, 0)
	var push := out.normalized() * 0.006
	var lo0: Vector3 = (a0[4] as Vector3).lerp(a0[5], 0.14)
	var hi0: Vector3 = (a0[4] as Vector3).lerp(a0[5], 0.90)
	var lo1: Vector3 = (a1[4] as Vector3).lerp(a1[5], 0.14)
	var hi1: Vector3 = (a1[4] as Vector3).lerp(a1[5], 0.90)
	var m := Vector3(sx, 1, 1)
	_quad("Windows", lo0 * m + push, lo1 * m + push, hi1 * m + push, hi0 * m + push, out)


func _top_glass(z0: float, z1: float) -> void:
	var a0 := _half(z0)
	var a1 := _half(z1)
	var e0: Vector3 = a0[5]
	var e1: Vector3 = a1[5]
	var up := Vector3(0, 0.012, 0)
	_quad("Windows", Vector3(-e0.x * 0.9, e0.y, z0) + up, Vector3(e0.x * 0.9, e0.y, z0) + up, Vector3(e1.x * 0.9, e1.y, z1) + up, Vector3(-e1.x * 0.9, e1.y, z1) + up, Vector3.UP)


func _rect_z(mat: String, x0: float, x1: float, y0: float, y1: float, z: float, facing: float) -> void:
	_quad(mat, Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), Vector3(0, 0, facing))


func _box(mat: String, c: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			v[(axis + 2) % 3] = h[(axis + 2) % 3]
			var o := c + n * h[axis]
			_quad(mat, o - u - v, o + u - v, o + u + v, o - u + v, n)
