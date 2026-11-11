class_name TrackBuilder
extends RefCounted
## Runtime construction of a track from its TrackPath (cheap ribbons + collision), plus the
## offline-baked terrain/trees (tools/bake_trk01.gd). World units = metres.

const RAIL_OFFSET := 4.35        ## m from centreline
const SHOULDER_OUT := 4.7
const COLLISION_HALF_WIDTH := 5.2
const TERRAIN_PATH := "res://game/assets/models/trk01_terrain.res"
const TREES_PATH := "res://game/assets/models/trk01_trees.res"
const BUSHES_PATH := "res://game/assets/models/trk01_bushes.res"
const TUFTS_PATH := "res://game/assets/models/trk01_tufts.res"
const TEX_DIR := "res://game/assets/textures/"
const SUN_EULER_DEG := Vector3(-50, -35, 0)

static var _tex_cache: Dictionary = {}


## Imported (VRAM-compressed) CC0 texture from game/assets/textures/ph/.
static func ph(file: String) -> Texture2D:
	return load(TEX_DIR + "ph/" + file) as Texture2D


## Baked Image resource -> ImageTexture (cached). Returns null if the bake is missing.
static func tex(name: String) -> ImageTexture:
	if _tex_cache.has(name):
		return _tex_cache[name]
	var path := TEX_DIR + name + ".res"
	var t: ImageTexture = null
	if ResourceLoader.exists(path):
		t = ImageTexture.create_from_image(load(path) as Image)
	else:
		push_warning("texture not baked: %s (run tools/bake_textures.gd)" % name)
	_tex_cache[name] = t
	return t


static func build(root: Node3D, path: TrackPath, road_width: float) -> void:
	var track := Node3D.new()
	track.name = "Track"
	root.add_child(track)
	var hw := road_width * 0.5
	_road(track, path, hw)
	_shoulders(track, path, hw)
	_rails(track, path)
	_collision(track, path)
	_lamps(track, path)
	_chevrons(track, path)
	_gantry(track, path, 30.0, Color(0.9, 0.15, 0.1))
	_gantry(track, path, path.length - 40.0, Color(0.95, 0.95, 0.95))
	_baked(track)


static func spawn_transform(path: TrackPath, s: float = 22.0) -> Transform3D:
	return path.transform_at(s, 0.0, 0.05)


# ---------- visual ribbons ----------
static func _ribbon(path: TrackPath, lat_a: float, lat_b: float, lift_a: float, lift_b: float, uv_metres: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in path.count():
		var c := path.positions[i]
		var r := path.right(i)
		var s := path.distance_at(i)
		# right edge first: clockwise from above = Godot front face
		st.set_tangent(Plane(r.x, r.y, r.z, 1.0))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(lat_b if uv_metres else 1.0, s))
		st.add_vertex(c + r * lat_b + Vector3.UP * lift_b)
		st.set_tangent(Plane(r.x, r.y, r.z, 1.0))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(lat_a if uv_metres else 0.0, s))
		st.add_vertex(c + r * lat_a + Vector3.UP * lift_a)
	return st.commit()


static func _road(track: Node3D, path: TrackPath, hw: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Road"
	mi.mesh = _ribbon(path, -hw, hw, 0.0, 0.0, true)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/assets/shaders/road.gdshader")
	mat.set_shader_parameter("half_width", hw)
	mat.set_shader_parameter("albedo_tex", ph("asphalt_02_diffuse_1k.jpg"))
	mat.set_shader_parameter("normal_tex", ph("asphalt_02_nor_gl_1k.jpg"))
	mat.set_shader_parameter("rough_tex", ph("asphalt_02_rough_1k.jpg"))
	mat.set_shader_parameter("dapple", tex("dapple"))
	track.set_meta("road_material", mat)
	mi.material_override = mat
	track.add_child(mi)


static func _shoulders(track: Node3D, path: TrackPath, hw: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.15, 1.1, 1.0)   # lighter, worn concrete gutter
	mat.albedo_texture = ph("asphalt_02_diffuse_1k.jpg")
	mat.uv1_scale = Vector3(1.0, 0.2, 1.0)
	mat.roughness = 1.0
	for side: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.name = "Shoulder"
		var a := hw * side
		var b := SHOULDER_OUT * side
		mi.mesh = _ribbon(path, minf(a, b), maxf(a, b), -0.01, -0.01, false)
		mi.material_override = mat
		track.add_child(mi)


static func _rails(track: Node3D, path: TrackPath) -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.8, 0.81, 0.82)
	steel.metallic = 0.25
	steel.roughness = 0.5
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var post_xf: Array[Transform3D] = []
	var refl_xf: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in path.count():
			var base := path.positions[i] + path.right(i) * RAIL_OFFSET * side
			var n := -path.right(i) * side
			st.set_normal(n)
			st.add_vertex(base + Vector3.UP * 0.42)
			st.set_normal(n)
			st.add_vertex(base + Vector3.UP * 0.74)
			if i % 2 == 0:
				var basis := Basis(Vector3.UP, path.headings[i])
				post_xf.append(Transform3D(basis, base + path.right(i) * 0.08 * side + Vector3.UP * 0.37))
				if i % 6 == 0:
					refl_xf.append(Transform3D(basis, base - path.right(i) * 0.03 * side + Vector3.UP * 0.58))
		var mi := MeshInstance3D.new()
		mi.name = "Rail"
		mi.mesh = st.commit()
		mi.material_override = steel
		track.add_child(mi)
	var post := BoxMesh.new()
	post.size = Vector3(0.1, 0.74, 0.1)
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.42, 0.43, 0.45)
	track.add_child(_multimesh("RailPosts", post, post_xf, post_mat))
	var refl := BoxMesh.new()
	refl.size = Vector3(0.06, 0.07, 0.07)
	var refl_mat := StandardMaterial3D.new()
	refl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	refl_mat.albedo_color = Color(1.0, 0.55, 0.12)
	track.add_child(_multimesh("Reflectors", refl, refl_xf, refl_mat))


static func _multimesh(n: String, mesh: Mesh, xf: Array[Transform3D], mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = mat
	return mmi


# ---------- collision ----------
static func _collision(track: Node3D, path: TrackPath) -> void:
	var body := StaticBody3D.new()
	body.name = "TrackCollision"
	var faces := PackedVector3Array()
	var n := path.count()
	for i in n - 1:
		var c0 := path.positions[i]
		var c1 := path.positions[i + 1]
		var r0 := path.right(i)
		var r1 := path.right(i + 1)
		# drivable surface
		var a := c0 - r0 * COLLISION_HALF_WIDTH
		var b := c0 + r0 * COLLISION_HALF_WIDTH
		var c := c1 - r1 * COLLISION_HALF_WIDTH
		var d := c1 + r1 * COLLISION_HALF_WIDTH
		faces.append_array([a, c, b, b, c, d])
		# rail walls (both sides), from below the road to 2.2 m
		for side: float in [-1.0, 1.0]:
			var w0 := c0 + r0 * RAIL_OFFSET * side
			var w1 := c1 + r1 * RAIL_OFFSET * side
			var lo := Vector3.DOWN * 0.6
			var hi := Vector3.UP * 2.2
			faces.append_array([w0 + lo, w0 + hi, w1 + lo, w1 + lo, w0 + hi, w1 + hi])
	# end caps so the car cannot leave either end of the road
	for e: int in [0, n - 1]:
		var c := path.positions[e]
		var r := path.right(e) * COLLISION_HALF_WIDTH
		faces.append_array([c - r + Vector3.DOWN, c - r + Vector3.UP * 2.2, c + r + Vector3.DOWN, c + r + Vector3.DOWN, c - r + Vector3.UP * 2.2, c + r + Vector3.UP * 2.2])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	track.add_child(body)


# ---------- furniture ----------
static func _lamps(track: Node3D, path: TrackPath) -> void:
	var poles: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	var k := 0
	var i := 20
	while i < path.count() - 10:
		var side := -1.0 if k % 2 == 0 else 1.0
		var r := path.right(i)
		var base := path.positions[i] + r * 5.0 * side
		var basis := Basis(Vector3.UP, path.headings[i])
		poles.append(Transform3D(basis, base + Vector3.UP * 3.2))
		heads.append(Transform3D(basis, base - r * side * 1.6 + Vector3.UP * 6.4))
		k += 1
		i += 60
	var pole := BoxMesh.new()
	pole.size = Vector3(0.16, 6.6, 0.16)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.2, 0.21, 0.23)
	track.add_child(_multimesh("LampPoles", pole, poles, pole_mat))
	var head := BoxMesh.new()
	head.size = Vector3(3.4, 0.14, 0.34)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.3, 0.31, 0.33)
	track.add_child(_multimesh("LampHeads", head, heads, head_mat))


static func _chevrons(track: Node3D, path: TrackPath) -> void:
	# Boards on the outside of every corner tighter than 40 m radius, facing oncoming traffic.
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 0.75)
	var groups := {1.0: [] as Array[Transform3D], -1.0: [] as Array[Transform3D]}
	var last := -100
	for i in path.count():
		var k := path.curvature[i]
		if absf(k) < 1.0 / 40.0 or i - last < 4:
			continue
		last = i
		var turn_left := k > 0.0
		var outer := -1.0 if turn_left else 1.0   # right vector sign of the outside
		var pos := path.positions[i] + path.right(i) * (RAIL_OFFSET + 0.25) * outer + Vector3.UP * 1.35
		# face the inside of the corner (toward the driver sweeping through it)
		var basis := Basis(Vector3.UP, path.headings[i] + (PI * 0.5 if turn_left else -PI * 0.5))
		(groups[1.0 if not turn_left else -1.0] as Array[Transform3D]).append(Transform3D(basis, pos))
	for dir: float in groups:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://game/assets/shaders/chevron.gdshader")
		mat.set_shader_parameter("dir", dir)
		track.add_child(_multimesh("Chevrons", quad, groups[dir], mat))


static func _gantry(track: Node3D, path: TrackPath, s: float, banner: Color) -> void:
	var t := path.transform_at(s)
	var g := Node3D.new()
	g.name = "Gantry"
	g.transform = t
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.17, 0.2)
	var ban := StandardMaterial3D.new()
	ban.albedo_color = banner
	ban.emission_enabled = true
	ban.emission = banner
	ban.emission_energy_multiplier = 0.5
	for x: float in [-4.9, 4.9]:
		g.add_child(_box(Vector3(0.3, 6.0, 0.3), Vector3(x, 3.0, 0), dark))
	g.add_child(_box(Vector3(10.1, 0.9, 0.25), Vector3(0, 5.6, 0), ban))
	g.add_child(_box(Vector3(10.1, 0.12, 0.3), Vector3(0, 6.1, 0), dark))
	track.add_child(g)


static func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	return m


# ---------- baked scenery ----------
static func _baked(track: Node3D) -> void:
	if ResourceLoader.exists(TERRAIN_PATH):
		var mi := MeshInstance3D.new()
		mi.name = "Terrain"
		mi.mesh = load(TERRAIN_PATH)
		var tm := ShaderMaterial.new()
		tm.shader = load("res://game/assets/shaders/terrain.gdshader")
		tm.set_shader_parameter("grass_tex", ph("leafy_grass_diffuse_1k.jpg"))
		tm.set_shader_parameter("ground_tex", ph("forrest_ground_01_diffuse_1k.jpg"))
		tm.set_shader_parameter("dapple", tex("dapple"))
		mi.material_override = tm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.add_child(mi)
		track.set_meta("terrain_material", tm)
	else:
		push_warning("TRK-01 terrain not baked: run tools/bake_trk01.gd")
	var big := _cutout(ph("imp_jacaranda_tree.png"), 0.74, 0.38)
	var small := _cutout(ph("imp_island_tree_02.png"), 0.74, 0.38)
	var tuft := _cutout(tex("tuft"), 0.34, 0.42)
	for def: Array in [[TREES_PATH, "Trees", big, true], ["res://game/assets/models/trk01_trees_b.res", "TreesB", small, true],
			[BUSHES_PATH, "Bushes", small, false], [TUFTS_PATH, "Tufts", tuft, false]]:
		if ResourceLoader.exists(def[0]):
			var mmi := MultiMeshInstance3D.new()
			mmi.name = def[1]
			mmi.multimesh = (load(def[0]) as TreeField).to_multimesh()
			mmi.material_override = def[2]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if def[3] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			track.add_child(mmi)


## Alpha-scissor foliage card material (no blending => no sorting, depth-tested, mobile friendly).
static func _cutout(t: Texture2D, wrap_min: float, wrap_gain: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://game/assets/shaders/foliage.gdshader")
	m.set_shader_parameter("tex", t)
	m.set_shader_parameter("wrap_min", wrap_min)
	m.set_shader_parameter("wrap_gain", wrap_gain)
	m.set_shader_parameter("sun_dir", Basis.from_euler(SUN_EULER_DEG * PI / 180.0).z)
	return m
