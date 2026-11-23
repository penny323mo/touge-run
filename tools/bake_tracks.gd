extends SceneTree
## Offline bake of terrain + verge + vegetation / buildings for EVERY track in TrackCatalog.
## godot --headless --path . --script tools/bake_tracks.gd
## Outputs per track <key> (e.g. trk01): game/assets/models/<key>_terrain.res, _trees.res, _trees_b.res,
##   _bushes.res, _tufts.res, _buildings.res (TreeField) and <key>_bake.json (source hash + stats).
## Terrain model: least-squares plane through the road + inverse-distance-weighted road residuals
## (so the ground meets the road everywhere and falls/rises naturally between switchbacks) + noise.

const GRID := 8.0
const RADIUS := 200.0
const VERGE_IN := 4.7
const VERGE_OUT := 12.0
const CORRIDOR_OUT := 34.0     ## near tunnels a finer road-following strip carries the hill out to here
const OUT := "res://game/assets/models/"

var path: TrackPath
var bk: Dictionary = {}
var ctrl: PackedVector3Array = PackedVector3Array()   # every 3rd centreline sample
var ctrl_res: PackedFloat32Array = PackedFloat32Array()
var plane := Vector3.ZERO  # a, b, c : y = a x + b z + c
var noise := FastNoiseLite.new()
var noise2 := FastNoiseLite.new()


func _initialize() -> void:
	noise.seed = 7
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	noise2.seed = 99
	noise2.frequency = 0.05
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var ok := true
	var only := OS.get_environment("BAKE_ONLY")           # e.g. BAKE_ONLY=trk01l: just that course
	for def: Dictionary in TrackCatalog.every():
		if only != "" and TrackCatalog.file_key(def) != only:
			continue
		ok = _bake_one(def) and ok
	quit(0 if ok else 1)


var cur_def: Dictionary = {}
var _last_i: int = 0          ## centreline sample nearest the point of the last _terrain() call


## Tunnels run under a hill (Penny 2026-11-17: "a tube in the middle of nowhere is not real"):
## metres past the nearest portal for centreline sample i (0 inside a tunnel, INF without tunnels).
func _tunnel_e(i: int) -> float:
	var s := path.distance_at(i)
	var e := INF
	for t: Array in cur_def.get("tunnels", []):
		e = minf(e, maxf(0.0, maxf(float(t[0]) - s, s - float(t[1]))))
	return e


## Hill above the road level at sample i, d metres to the side: a full dome over the tunnel, and past
## each portal the same hill either side of an open cutting, dying away over 55 m.
func _cover(i: int, d: float) -> float:
	var e := _tunnel_e(i)
	if e > 60.0:
		return 0.0
	var dome := TrackBuilder.TUNNEL_COVER * (1.0 - smoothstep(16.0, 85.0, d))
	if e <= 0.0:
		return dome
	return dome * (1.0 - smoothstep(0.0, 55.0, e)) * smoothstep(7.0, 15.0 + e * 0.15, d)


## Ground height at p, lat metres beside centreline sample i, with that sample's own hill (the
## nearest-sample lookup in _terrain can pick a sample past the portal and drop the hill to the road).
func _hill_y(i: int, p: Vector3, lat: float) -> float:
	return maxf(_terrain(p.x, p.z).x, path.positions[i].y + _cover(i, absf(lat)))


## 1 near a tunnel (its corridor strip is laid over the ground grid), 0 from 60 m past the portals.
func _corridor(i: int) -> float:
	return 1.0 - smoothstep(42.0, 58.0, _tunnel_e(i))


## Nothing grows where the road runs through a tunnel (the shell would have crowns poking through it).
func _tunnel_at(i: int, lat: float) -> bool:
	return lat < 16.0 and TrackCatalog.in_tunnel(cur_def, path.distance_at(i), 14.0)


## Clearings around the corner landmarks (TrackBuilder.landmark_places): Vector4(x, y, z, radius).
var _lm_spots: Array[Vector4] = []


func _near_landmark(p: Vector3) -> bool:
	for c: Vector4 in _lm_spots:
		if Vector2(p.x - c.x, p.z - c.z).length() < c.w:
			return true
	return false


func _bake_one(def: Dictionary) -> bool:
	var t0 := Time.get_ticks_msec()
	var key := TrackCatalog.file_key(def)
	bk = TrackTheme.get_theme(def["theme"])["bake"]
	path = TrackCatalog.build_path(def)
	cur_def = def
	if def.has("base"):                       # long version: as densely wooded as the short one
		bk = (bk as Dictionary).duplicate()
		bk["tree_count"] = int(float(bk["tree_count"]) * path.length / TrackCatalog.build_path(TrackCatalog.get_def(def["base"])).length)
	ctrl.clear()
	ctrl_res.clear()
	_lm_spots.clear()
	if not bk["buildings"]:
		for lm: Dictionary in TrackBuilder.landmark_places(path):
			var i := int(lm["i"])
			var c := path.positions[i] + path.right(i) * float(lm["side"]) * (float(lm["lat"]) + 0.8)
			_lm_spots.append(Vector4(c.x, c.y, c.z, [2.2, 3.6, 3.8][int(lm["kind"])]))
	_fit_plane()
	for i in range(0, path.count(), 3):
		var p := path.positions[i]
		ctrl.append(p)
		ctrl_res.append(p.y - _plane_y(p.x, p.z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := _terrain_grid(st)
	tris += _verge(st)
	st.generate_normals()
	var e := ResourceSaver.save(st.commit(), OUT + key + "_terrain.res", ResourceSaver.FLAG_COMPRESS)
	var counts := {}
	var fields := {"trees": null, "trees_b": null, "bushes": null, "tufts": null, "buildings": null}
	if int(bk["tree_count"]) > 0:
		var both := _trees()
		fields["trees"] = both[0]
		fields["trees_b"] = both[1]
	if not (bk["bush_rows"] as Array).is_empty():
		fields["bushes"] = _bushes()
	if bk["tufts"]:
		fields["tufts"] = _tufts()
	if bk["buildings"]:
		fields["buildings"] = _buildings()
		fields["trees_b"] = _street_trees()
	for name: String in fields:
		var file := OUT + key + "_" + name + ".res"
		if fields[name] != null:
			ResourceSaver.save(fields[name], file, ResourceSaver.FLAG_COMPRESS)
			counts[name] = (fields[name] as TreeField).instance_count()
		elif FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	var info := {"track": def["id"], "segments_hash": str(def["segments"]).sha256_text(), "terrain_tris": tris, "counts": counts,
		"grid_m": GRID, "radius_m": RADIUS, "bake_ms": Time.get_ticks_msec() - t0}
	FileAccess.open(OUT + key + "_bake.json", FileAccess.WRITE).store_string(JSON.stringify(info, "  "))
	print("bake ", key, " ", JSON.stringify(info), " save=", e)
	return e == OK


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
	var imin := 0
	for i in ctrl.size():
		var dx := ctrl[i].x - x
		var dz := ctrl[i].z - z
		var d2 := dx * dx + dz * dz
		if d2 < dmin2:
			dmin2 = d2
			imin = i
		var w := 1.0 / ((d2 + 9.0) * (d2 + 9.0))
		wsum += w
		rsum += w * ctrl_res[i]
	var d := sqrt(dmin2)
	var res := rsum / wsum * (1.0 - smoothstep(140.0, 260.0, d))
	var amp := smoothstep(9.0, 60.0, d)
	var far := smoothstep(45.0, 200.0, d)
	var na: float = bk["noise_amp"]
	var h := _plane_y(x, z) + res + (noise.get_noise_2d(x, z) * (9.0 + 14.0 * far) + noise2.get_noise_2d(x, z) * 0.8) * amp * na + far * far * float(bk["far_rise"])
	# Coast themes: the ground falls to the sea on the road's right and climbs into a bluff on its left.
	var drop := float(bk.get("sea_drop", 0.0))
	if drop != 0.0:
		var r := path.right(mini(imin * 3, path.count() - 1))
		var side := (x - ctrl[imin].x) * r.x + (z - ctrl[imin].z) * r.z
		h += (-drop if side > 0.0 else drop * 0.6) * smoothstep(9.0, 75.0, d)
	_last_i = mini(imin * 3, path.count() - 1)
	var cover := _cover(_last_i, d)
	if cover > 0.0:
		h = maxf(h, path.positions[_last_i].y + cover)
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
			var pf := _corridor(_last_i)
			if pf > 0.0:
				# under the tunnel corridor strips: kept below them, and well under the road at the portals
				h -= 3.0 * pf * (1.0 - smoothstep(CORRIDOR_OUT - 10.0, CORRIDOR_OUT - 1.0, t.y))
				if t.y < 17.0 and _tunnel_e(_last_i) < 12.0:   # shell foot (7.9 m) + one grid cell
					h = minf(h, path.positions[_last_i].y - 2.0)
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
				if _tunnel_e(i) <= 0.0:
					# in the tunnel: flat under the kerb slab up to the shell, then straight up to the hill
					p.y = c.y - 0.06 if lat <= 7.0 else _hill_y(i, p, lat) - (0.35 if k == rings.size() - 1 else 0.0)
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
	return tris + _tunnel_hill(st)


## Near tunnels: the hill from the verge out to CORRIDOR_OUT on a road-following strip (the coarse
## grid could not make a clean portal), and the hilltop over the tunnel itself.
func _tunnel_hill(st: SurfaceTool) -> int:
	if (cur_def.get("tunnels", []) as Array).is_empty():
		return 0
	var tris := 0
	var rings := [VERGE_OUT, 17.0, 23.0, CORRIDOR_OUT]
	var green := _colour(0.0, 0.0, 0.0, 99.0)
	for side: float in [-1.0, 1.0]:
		var prev: Array = []
		for i in path.count():
			var pf := _corridor(i)
			if pf <= 0.0:
				prev = []
				continue
			var c := path.positions[i]
			var r := path.right(i) * side
			var row: Array = []
			for k in rings.size():
				var p := c + r * float(rings[k])
				var tuck := 0.35 if (k == 0 or k == rings.size() - 1) else 0.35 * (1.0 - pf)
				p.y = _hill_y(i, p, float(rings[k])) - tuck
				row.append(p)
			if not prev.is_empty():
				for k in rings.size() - 1:
					var a: Vector3 = prev[k]
					var b: Vector3 = prev[k + 1]
					var c2: Vector3 = row[k]
					var d: Vector3 = row[k + 1]
					var slope := absf(b.y - a.y) / (float(rings[k + 1]) - float(rings[k]))
					var col := _colour(a.x, a.z, slope, 99.0)
					var quad: Array = [a, c2, b, b, c2, d] if side > 0.0 else [a, b, c2, b, d, c2]
					for v: Vector3 in quad:
						st.set_color(col)
						st.add_vertex(v)
					tris += 2
			prev = row
	# hilltop over the tube, joining the verge's 9.5 m ring on both sides
	var top := [-9.5, -5.0, 0.0, 5.0, 9.5]
	var prev_t: Array = []
	for i in path.count():
		if _tunnel_e(i) > 0.0:
			prev_t = []
			continue
		var c := path.positions[i]
		var r := path.right(i)
		var row: Array = []
		for lat: float in top:
			var p := c + r * lat
			p.y = _hill_y(i, p, lat)
			row.append(p)
		if not prev_t.is_empty():
			for k in top.size() - 1:
				for v: Vector3 in [prev_t[k], row[k], prev_t[k + 1], prev_t[k + 1], row[k], row[k + 1]]:
					st.set_color(green)
					st.add_vertex(v)
				tris += 2
		prev_t = row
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
	var tree_count: int = bk["tree_count"]
	var lat_min: float = bk["tree_lat_min"]
	var big_ratio: float = bk["tree_big_ratio"]
	while placed < tree_count and guard < tree_count * 40:
		guard += 1
		var i := rng.randi_range(0, n - 1)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		# (the extra random draw happens only on coast themes, so other courses bake exactly as before)
		if float(bk.get("sea_side_clear", 0.0)) > 0.0 and side > 0.0 and rng.randf() < float(bk["sea_side_clear"]):
			continue  # coast: keep the seaward side open so the water is visible from the road
		var lat := lat_min + pow(rng.randf(), 2.0) * 115.0
		var p := path.positions[i] + path.right(i) * side * lat + path.forward(i) * rng.randf_range(-3.0, 3.0)
		var t := _terrain(p.x, p.z)
		if t.y < lat_min - 0.5:
			continue  # too close to another part of the road
		if _tunnel_at(i, lat):
			continue
		if lat > 30.0 and noise.get_noise_2d(p.x * 2.0 + 500.0, p.z * 2.0) < -0.3:
			continue  # clearings further out
		var sp := 0 if rng.randf() < (big_ratio if lat < 22.0 else big_ratio * 0.65) else 1
		var s := rng.randf_range(0.42, 0.78) if sp == 0 else rng.randf_range(1.5, 3.0)
		p.y = (_verge_y(i, side, lat) if lat < VERGE_OUT else t.x) - 0.15
		if _near_landmark(p):
			continue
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
			for row: Array in bk["bush_rows"]:
				if rng.randf() > float(row[2]):
					continue
				var lat := rng.randf_range(row[0], row[1])
				var p := path.positions[i] + path.right(i) * side * lat + path.forward(i) * rng.randf_range(-1.0, 1.0)
				p.y = _verge_y(i, side, lat)
				if _tunnel_at(i, lat):
					continue
				var s := rng.randf_range(0.75, 1.3)
				var bxf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s)), p)
				var bt := rng.randf_range(0.8, 1.05)
				if _near_landmark(p):
					continue                          # (after the draws: the rest of the course bakes as before)
				xf.append(bxf)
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
				if _tunnel_at(i, lat):
					continue
				var s := rng.randf_range(0.7, 1.3)
				xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
				var t := rng.randf_range(0.85, 1.15)
				cols.append(Color(t, t, t * 0.9))
	return _field(_cross_card(1.7, 0.85, 0.05), xf, cols)


## City blocks. Each lot = podium + (for tall lots) a set-back tower + rooftop plant; plus a ring of
## distant towers for the skyline. Unit-cube instances; colour = style seeds for facade.gdshader.
func _buildings() -> TreeField:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	for side: float in [-1.0, 1.0]:
		var i := 2
		while i < path.count() - 2:
			var w := rng.randf_range(14.0, 30.0)
			var depth := rng.randf_range(14.0, 24.0)
			var tall := rng.randf() < 0.42
			var podium := rng.randf_range(9.0, 21.0)
			var lat := 9.2 + depth * 0.5
			var c := path.positions[i] + path.right(i) * side * lat
			var yaw := path.headings[i]
			# every corner and edge of the footprint clear of every road (centre-only let corners
			# poke into the road on the inside of bends)
			if _footprint_clear(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(depth, 1.0, w)), c), BUILDING_CLEAR_M):
				var by := path.positions[i].y - 0.6
				var col := Color(rng.randf(), rng.randf(), rng.randf())
				xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(depth, podium, w)), Vector3(c.x, by + podium * 0.5, c.z)))
				cols.append(col)
				var top := podium
				if tall:
					var th := rng.randf_range(22.0, 70.0)
					var inset := rng.randf_range(0.62, 0.86)
					var tc := c + path.right(i) * side * depth * (1.0 - inset) * 0.4
					var tcol := Color(col.r, col.g if rng.randf() < 0.5 else rng.randf_range(0.8, 1.0), rng.randf())
					xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(depth * inset, th, w * inset)), Vector3(tc.x, by + podium + th * 0.5, tc.z)))
					cols.append(tcol)
					top = podium + th
					c = tc
				if rng.randf() < 0.75:               # rooftop plant room
					var rs := rng.randf_range(3.0, 7.0)
					xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(rs, rng.randf_range(2.0, 4.5), rs * 1.4)), Vector3(c.x, by + top + 1.2, c.z)))
					cols.append(Color(col.r, 0.1, col.b * 0.4))
			i += int((w + rng.randf_range(1.0, 5.0)) / TrackPath.DS)
	# skyline ring
	var mn := Vector3(INF, 0, INF)
	var mx := Vector3(-INF, 0, -INF)
	for p in path.positions:
		mn.x = minf(mn.x, p.x); mn.z = minf(mn.z, p.z); mx.x = maxf(mx.x, p.x); mx.z = maxf(mx.z, p.z)
	var placed := 0
	var guard := 0
	while placed < 150 and guard < 4000:
		guard += 1
		var p := Vector3(rng.randf_range(mn.x - 330.0, mx.x + 330.0), 0, rng.randf_range(mn.z - 330.0, mx.z + 330.0))
		var d := _terrain(p.x, p.z).y
		if d < 62.0 or d > 340.0:
			continue
		var h := rng.randf_range(28.0, 70.0) + (rng.randf_range(40.0, 110.0) if rng.randf() < 0.3 else 0.0)
		var fw := rng.randf_range(18.0, 40.0)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(fw, h, fw * rng.randf_range(0.7, 1.3))), Vector3(p.x, path.positions[0].y + h * 0.5 - 1.0, p.z)))
		cols.append(Color(rng.randf(), rng.randf(), rng.randf()))
		placed += 1
	return _field(null, xf, cols)


const BUILDING_CLEAR_M := 8.6   ## no building nearer the centreline (road 3.5 + barrier + pavement)

func _footprint_clear(xf: Transform3D, clear: float) -> bool:
	for sx: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
		for sz: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
			var p := xf * Vector3(sx, 0.0, sz)
			var q := path.positions[path.nearest_index(p)]
			if Vector2(p.x - q.x, p.z - q.z).length() < clear:
				return false
	return true


## Street trees in the pavement strip between barrier and buildings (uses the small-tree impostor).
func _street_trees() -> TreeField:
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	for side: float in [-1.0, 1.0]:
		var i := 6 + (5 if side > 0.0 else 0)
		while i < path.count() - 4:
			if absf(path.curvature[i]) < 0.03:      # keep tight corners clear
				var p := path.positions[i] + path.right(i) * side * 6.5
				if _terrain(p.x, p.z).y >= 6.0:
					var s := rng.randf_range(1.5, 2.1)
					xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p + Vector3.DOWN * 0.1))
					var t := rng.randf_range(0.75, 1.0)
					cols.append(Color(t, t, t * 0.9))
			i += rng.randi_range(10, 15)
	return _field(_impostor_mesh("island_tree_02"), xf, cols)
