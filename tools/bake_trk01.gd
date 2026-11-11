extends SceneTree
## Offline bake of TRK-01 terrain + verge + tree placement from the centreline (Trk01.SEGMENTS).
## godot --headless --path . --script tools/bake_trk01.gd
## Outputs: res://game/assets/models/trk01_terrain.res (ArrayMesh, vertex colours)
##          res://game/assets/models/trk01_trees.res   (MultiMesh incl. pine mesh)
##          res://game/assets/models/trk01_bake.json   (source hash + stats)
## Terrain model: least-squares mountainside plane + inverse-distance-weighted road residuals
## (so the hillside meets the road everywhere and falls/rises naturally between switchbacks) + noise.

const GRID := 8.0
const RADIUS := 200.0
const VERGE_IN := 4.7
const VERGE_OUT := 12.0
const TREE_COUNT := 1700

var path: TrackPath
var ctrl: PackedVector3Array = PackedVector3Array()   # every 3rd centreline sample
var ctrl_res: PackedFloat32Array = PackedFloat32Array()
var plane := Vector3.ZERO  # a, b, c : y = a x + b z + c
var noise := FastNoiseLite.new()
var noise2 := FastNoiseLite.new()


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	path = Trk01.build()
	_fit_plane()
	for i in range(0, path.count(), 3):
		var p := path.positions[i]
		ctrl.append(p)
		ctrl_res.append(p.y - _plane_y(p.x, p.z))
	noise.seed = 7
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	noise2.seed = 99
	noise2.frequency = 0.05

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := _terrain_grid(st)
	tris += _verge(st)
	st.generate_normals()
	var mesh := st.commit()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://game/assets/models"))
	var e1 := ResourceSaver.save(mesh, "res://game/assets/models/trk01_terrain.res", ResourceSaver.FLAG_COMPRESS)
	var both := _trees()
	var mm: TreeField = both[0]
	var e2 := ResourceSaver.save(mm, "res://game/assets/models/trk01_trees.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(both[1], "res://game/assets/models/trk01_trees_b.res", ResourceSaver.FLAG_COMPRESS)
	var bushes := _bushes()
	var tufts := _tufts()
	ResourceSaver.save(bushes, "res://game/assets/models/trk01_bushes.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(tufts, "res://game/assets/models/trk01_tufts.res", ResourceSaver.FLAG_COMPRESS)
	var info := {"track": Trk01.TRACK_ID, "segments_hash": str(Trk01.SEGMENTS).sha256_text(), "terrain_tris": tris,
		"trees": mm.instance_count() + (both[1] as TreeField).instance_count(), "bushes": bushes.instance_count(), "tufts": tufts.instance_count(), "grid_m": GRID, "radius_m": RADIUS, "bake_ms": Time.get_ticks_msec() - t0}
	FileAccess.open("res://game/assets/models/trk01_bake.json", FileAccess.WRITE).store_string(JSON.stringify(info, "  "))
	print("bake ", JSON.stringify(info), " save=", e1, ",", e2)
	quit(0 if e1 == OK and e2 == OK else 1)


func _fit_plane() -> void:
	var n := path.count()
	var mean := Vector3.ZERO
	for p in path.positions:
		mean += p
	mean /= n
	var sxx := 0.0; var sxz := 0.0; var szz := 0.0; var sxy := 0.0; var szy := 0.0
	for p in path.positions:
		var d := p - mean
		sxx += d.x * d.x; sxz += d.x * d.z; szz += d.z * d.z; sxy += d.x * d.y; szy += d.z * d.y
	var det := sxx * szz - sxz * sxz
	var a := (sxy * szz - szy * sxz) / det
	var b := (szy * sxx - sxy * sxz) / det
	plane = Vector3(a, b, mean.y - a * mean.x - b * mean.z)


func _plane_y(x: float, z: float) -> float:
	return plane.x * x + plane.y * z + plane.z


## Returns Vector2(height, nearest_distance_to_centreline).
func _terrain(x: float, z: float) -> Vector2:
	var wsum := 0.0
	var rsum := 0.0
	var dmin2 := INF
	for i in ctrl.size():
		var dx := ctrl[i].x - x
		var dz := ctrl[i].z - z
		var d2 := dx * dx + dz * dz
		if d2 < dmin2:
			dmin2 = d2
		var w := 1.0 / ((d2 + 9.0) * (d2 + 9.0))
		wsum += w
		rsum += w * ctrl_res[i]
	var d := sqrt(dmin2)
	var res := rsum / wsum * (1.0 - smoothstep(140.0, 260.0, d))
	var amp := smoothstep(9.0, 60.0, d)
	var far := smoothstep(45.0, 200.0, d)
	var h := _plane_y(x, z) + res + noise.get_noise_2d(x, z) * (9.0 + 14.0 * far) * amp + noise2.get_noise_2d(x, z) * 0.8 * amp + far * far * 34.0
	return Vector2(h, d)


func _colour(x: float, z: float, slope: float, d: float) -> Color:
	# rgb = bare-ground colour (rock on steep faces, dirt at the road edge); a = textured-grass weight.
	var rock := Color(0.42, 0.39, 0.35)
	var dirt := Color(0.36, 0.31, 0.24)
	var steep := smoothstep(0.75, 1.3, slope)
	var edge := 1.0 - smoothstep(4.8, 5.6, d)
	var bare := dirt.lerp(rock, steep)
	return Color(bare.r, bare.g, bare.b, clampf(1.0 - maxf(steep, edge), 0.0, 1.0))


func _terrain_grid(st: SurfaceTool) -> int:
	var mn := Vector3(INF, 0, INF)
	var mx := Vector3(-INF, 0, -INF)
	for p in path.positions:
		mn.x = minf(mn.x, p.x); mn.z = minf(mn.z, p.z); mx.x = maxf(mx.x, p.x); mx.z = maxf(mx.z, p.z)
	var x0 := mn.x - RADIUS
	var z0 := mn.z - RADIUS
	var nx := int((mx.x - mn.x + 2.0 * RADIUS) / GRID) + 2
	var nz := int((mx.z - mn.z + 2.0 * RADIUS) / GRID) + 2
	var hs := PackedFloat32Array(); hs.resize(nx * nz)
	var ds := PackedFloat32Array(); ds.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var t := _terrain(x0 + ix * GRID, z0 + iz * GRID)
			var h := t.x
			# Under the verge strip the coarse grid is pushed down so it never pokes through the road.
			h -= 1.6 * (1.0 - smoothstep(VERGE_OUT - 1.5, VERGE_OUT + 4.0, t.y))
			hs[iz * nx + ix] = h
			ds[iz * nx + ix] = t.y
	var tris := 0
	for iz in nz - 1:
		for ix in nx - 1:
			var i00 := iz * nx + ix
			var i10 := i00 + 1
			var i01 := i00 + nx
			var i11 := i01 + 1
			if minf(minf(ds[i00], ds[i10]), minf(ds[i01], ds[i11])) > RADIUS:
				continue
			var p00 := Vector3(x0 + ix * GRID, hs[i00], z0 + iz * GRID)
			var p10 := Vector3(p00.x + GRID, hs[i10], p00.z)
			var p01 := Vector3(p00.x, hs[i01], p00.z + GRID)
			var p11 := Vector3(p00.x + GRID, hs[i11], p00.z + GRID)
			var slope := maxf(absf(hs[i10] - hs[i00]), absf(hs[i01] - hs[i00])) / GRID
			var col := _colour(p00.x, p00.z, slope, ds[i00])
			# clockwise seen from above (+Y) = Godot front face
			for v: Vector3 in [p00, p10, p01, p01, p10, p11]:
				st.set_color(col)
				st.add_vertex(v)
			tris += 2
	return tris


func _verge(st: SurfaceTool) -> int:
	# Road-following strip on both sides: inner edge at the shoulder, outer edge on the terrain surface.
	var tris := 0
	var rings := [VERGE_IN, 7.0, 9.5, VERGE_OUT]
	for side: float in [-1.0, 1.0]:
		var prev: Array = []
		for i in path.count():
			var c := path.positions[i]
			var r := path.right(i) * side
			var row: Array = []
			for k in rings.size():
				var lat: float = rings[k]
				var p := c + r * lat
				var t := _terrain(p.x, p.z)
				var f := float(k) / float(rings.size() - 1)
				var blend := f * f * (3.0 - 2.0 * f)
				var target := t.x - (0.35 if k == rings.size() - 1 else 0.0)
				p.y = lerpf(c.y - 0.06, target, blend)
				row.append(p)
			if not prev.is_empty():
				for k in rings.size() - 1:
					var a: Vector3 = prev[k]
					var b: Vector3 = prev[k + 1]
					var c2: Vector3 = row[k]
					var d: Vector3 = row[k + 1]
					var slope := absf(b.y - a.y) / (float(rings[k + 1]) - float(rings[k]))
					var col := _colour(a.x, a.z, slope, float(rings[k]) + 1.0)
					var quad: Array = [a, c2, b, b, c2, d] if side > 0.0 else [a, b, c2, b, d, c2]
					for v: Vector3 in quad:
						st.set_color(col)
						st.add_vertex(v)
					tris += 2
			prev = row
	return tris


func _verge_y(i: int, side: float, lat: float) -> float:
	var c := path.positions[i]
	var p := c + path.right(i) * side * lat
	if lat <= VERGE_IN:
		return c.y
	var f := clampf((lat - VERGE_IN) / (VERGE_OUT - VERGE_IN), 0.0, 1.0)
	var blend := f * f * (3.0 - 2.0 * f)
	return lerpf(c.y - 0.06, _terrain(p.x, p.z).x, blend)


func _quad(st: SurfaceTool, centre: Vector3, r: Vector3, u: Vector3, w: float, h: float, shade_centre: Vector3) -> void:
	var a := centre - r * w * 0.5 - u * h * 0.5
	var b := centre + r * w * 0.5 - u * h * 0.5
	var c := centre - r * w * 0.5 + u * h * 0.5
	var d := centre + r * w * 0.5 + u * h * 0.5
	var pts: Array = [a, b, c, b, d, c]
	var uvs: Array = [Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for k in 6:
		var v: Vector3 = pts[k]
		# "fluffy" normals: radial from the clump centre, biased upward, so cards shade like a volume
		st.set_normal(((v - shade_centre).normalized() + Vector3.UP * 0.6).normalized())
		st.set_uv(uvs[k])
		st.set_color(Color.WHITE)
		st.add_vertex(v)


## Two crossed cards textured with the two views of a baked impostor atlas (left half | right half).
func _impostor_mesh(name: String, sink_frac: float = 0.0) -> ArrayMesh:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/assets/textures/ph/imp_%s.json" % name))
	var card: float = meta["card_m"]
	var cy: float = meta["centre_y_m"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in 2:
		var yaw := v * PI * 0.5
		var rv := Vector3(cos(yaw), 0, -sin(yaw))
		var centre := Vector3(0, cy - card * sink_frac, 0)
		var a := centre - rv * card * 0.5 - Vector3.UP * card * 0.5
		var b := centre + rv * card * 0.5 - Vector3.UP * card * 0.5
		var c := centre - rv * card * 0.5 + Vector3.UP * card * 0.5
		var d := centre + rv * card * 0.5 + Vector3.UP * card * 0.5
		var u0 := v * 0.5
		var pts: Array = [a, b, c, b, d, c]
		var uvs: Array = [Vector2(u0, 1), Vector2(u0 + 0.5, 1), Vector2(u0, 0), Vector2(u0 + 0.5, 1), Vector2(u0 + 0.5, 0), Vector2(u0, 0)]
		for k in 6:
			var p: Vector3 = pts[k]
			st.set_normal(((p - Vector3(0, cy * 0.6, 0)).normalized() + Vector3.UP * 0.8).normalized())
			st.set_uv(uvs[k])
			st.set_color(Color.WHITE)
			st.add_vertex(p)
	return st.commit()


func _cross_card(w: float, h: float, sink: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for yaw: float in [0.0, PI * 0.5]:
		var rv := Vector3(cos(yaw), 0, sin(yaw))
		_quad(st, Vector3(0, h * 0.5 - sink, 0), rv, Vector3.UP, w, h, Vector3(0, -1.0, 0))
	return st.commit()


func _field(mesh: ArrayMesh, xf: Array[Transform3D], cols: Array[Color]) -> TreeField:
	var tf := TreeField.new()
	tf.mesh = mesh
	for i in xf.size():
		var t := xf[i]
		for v: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			tf.transforms.append_array([v.x, v.y, v.z])
		tf.colors.append(cols[i])
	return tf


func _leaf_tint(rng: RandomNumberGenerator) -> Color:
	var t := rng.randf_range(0.78, 1.18)
	if rng.randf() < 0.07:
		return Color(1.7 * t, 1.0 * t, 0.5 * t)   # the odd autumn tree
	return Color(t * rng.randf_range(0.9, 1.05), t, t * rng.randf_range(0.8, 1.0))


## species 0 = big spreading canopy tree (roadside tunnel), 1 = small tree. Returns [field0, field1].
func _trees() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var xf: Array = [[] as Array[Transform3D], [] as Array[Transform3D]]
	var cols: Array = [[] as Array[Color], [] as Array[Color]]
	var n := path.count()
	var guard := 0
	var placed := 0
	while placed < TREE_COUNT and guard < TREE_COUNT * 40:
		guard += 1
		var i := rng.randi_range(0, n - 1)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var lat := 8.0 + pow(rng.randf(), 2.0) * 115.0
		var p := path.positions[i] + path.right(i) * side * lat + path.forward(i) * rng.randf_range(-3.0, 3.0)
		var t := _terrain(p.x, p.z)
		if t.y < 7.5:
			continue  # too close to another part of the road
		if lat > 30.0 and noise.get_noise_2d(p.x * 2.0 + 500.0, p.z * 2.0) < -0.3:
			continue  # clearings further out
		var sp := 0 if rng.randf() < (0.62 if lat < 20.0 else 0.4) else 1
		var s := rng.randf_range(0.42, 0.78) if sp == 0 else rng.randf_range(1.5, 3.0)
		p.y = (_verge_y(i, side, lat) if lat < VERGE_OUT else t.x) - 0.15
		(xf[sp] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.15), s)), p))
		var tint := rng.randf_range(0.82, 1.12)
		(cols[sp] as Array[Color]).append(Color(tint * rng.randf_range(0.92, 1.05), tint, tint * rng.randf_range(0.85, 1.0)))
		placed += 1
	return [_field(_impostor_mesh("jacaranda_tree"), xf[0], cols[0]), _field(_impostor_mesh("island_tree_02"), xf[1], cols[1])]


func _bushes() -> TreeField:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	for i in path.count():
		for side: float in [-1.0, 1.0]:
			for row: Array in [[5.9, 7.6, 0.8], [7.8, 10.5, 0.55]]:
				if rng.randf() > float(row[2]):
					continue
				var lat := rng.randf_range(row[0], row[1])
				var p := path.positions[i] + path.right(i) * side * lat + path.forward(i) * rng.randf_range(-1.0, 1.0)
				p.y = _verge_y(i, side, lat)
				var s := rng.randf_range(0.75, 1.3)
				xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s)), p))
				var bt := rng.randf_range(0.8, 1.05)
				cols.append(Color(bt, bt, bt * 0.92))
	return _field(_impostor_mesh("island_tree_02", 0.22), xf, cols)


func _tufts() -> TreeField:
	var rng := RandomNumberGenerator.new()
	rng.seed = 32
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	for i in path.count():
		for side: float in [-1.0, 1.0]:
			for k in 2:
				if rng.randf() > 0.85:
					continue
				var lat := rng.randf_range(4.75, 6.0)
				var p := path.positions[i] + path.right(i) * side * lat + path.forward(i) * rng.randf_range(-1.0, 1.0)
				p.y = _verge_y(i, side, lat)
				var s := rng.randf_range(0.7, 1.3)
				xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
				var t := rng.randf_range(0.85, 1.15)
				cols.append(Color(t, t, t * 0.9))
	return _field(_cross_card(1.7, 0.85, 0.05), xf, cols)
