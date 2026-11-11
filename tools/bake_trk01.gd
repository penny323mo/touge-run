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
const TREE_COUNT := 1900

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
	var mm := _trees()
	var e2 := ResourceSaver.save(mm, "res://game/assets/models/trk01_trees.res", ResourceSaver.FLAG_COMPRESS)
	var info := {"track": Trk01.TRACK_ID, "segments_hash": str(Trk01.SEGMENTS).sha256_text(), "terrain_tris": tris,
		"trees": mm.instance_count(), "grid_m": GRID, "radius_m": RADIUS, "bake_ms": Time.get_ticks_msec() - t0}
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
	var g := 0.5 + 0.5 * noise2.get_noise_2d(x * 0.6 + 300.0, z * 0.6)
	var grass := Color(0.06, 0.15, 0.06).lerp(Color(0.12, 0.23, 0.08), g)
	var rock := Color(0.27, 0.25, 0.23)
	var dirt := Color(0.25, 0.21, 0.16)
	var c := grass.lerp(rock, smoothstep(0.45, 0.9, slope))
	return c.lerp(dirt, (1.0 - smoothstep(5.0, 9.0, d)) * 0.8)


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


func _pine() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := Color(0.2, 0.14, 0.1)
	_cone(st, 0.0, 2.2, 0.22, 0.16, 5, trunk)
	_cone(st, 1.4, 4.4, 1.9, 0.0, 6, Color(0.1, 0.22, 0.13))
	_cone(st, 3.2, 6.4, 1.45, 0.0, 6, Color(0.12, 0.26, 0.15))
	_cone(st, 5.0, 8.2, 1.0, 0.0, 6, Color(0.15, 0.3, 0.17))
	st.generate_normals()
	return st.commit()


func _cone(st: SurfaceTool, y0: float, y1: float, r0: float, r1: float, sides: int, col: Color) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var b0 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
		var b1 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
		var t0 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
		var t1 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
		for v: Vector3 in [b0, b1, t0]:
			st.set_color(col)
			st.add_vertex(v)
		if r1 > 0.0:
			for v: Vector3 in [b1, t1, t0]:
				st.set_color(col)
				st.add_vertex(v)


func _trees() -> TreeField:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var n := path.count()
	var guard := 0
	while xf.size() < TREE_COUNT and guard < TREE_COUNT * 40:
		guard += 1
		var i := rng.randi_range(0, n - 1)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var lat := 13.0 + pow(rng.randf(), 1.6) * 120.0
		var p := path.positions[i] + path.right(i) * side * lat + path.forward(i) * rng.randf_range(-3.0, 3.0)
		var t := _terrain(p.x, p.z)
		if t.y < 12.5:
			continue  # too close to some other part of the road
		if noise.get_noise_2d(p.x * 2.0 + 500.0, p.z * 2.0) < -0.25:
			continue  # clearings
		var s := rng.randf_range(0.75, 1.5)
		p.y = t.x - 0.3
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.25), s)), p))
		var tint := rng.randf_range(0.75, 1.15)
		cols.append(Color(tint, tint, tint * rng.randf_range(0.85, 1.0)))
	var tf := TreeField.new()
	tf.mesh = _pine()
	for i in xf.size():
		var t := xf[i]
		for v: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			tf.transforms.append_array([v.x, v.y, v.z])
		tf.colors.append(cols[i])
	return tf
