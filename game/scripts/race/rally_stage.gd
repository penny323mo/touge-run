class_name RallyStage
extends Node3D
## Endless rally stage: lays road chunks from RallyGen ahead of the player and removes them behind.
## `path` is the whole stage so far (append-only), shared with the car, the HUD and the drivers;
## each chunk owns its own meshes, collision and roadside scenery.

const DEF := {"id": "RALLY", "name": "ENDLESS RALLY", "theme": "rally", "segments": [], "start_y": 60.0, "blurb": "Random stage, no finish"}
const AHEAD_M := 520.0             ## road is always laid at least this far in front of the player
const BEHIND_M := 240.0            ## chunks that end further back than this are removed
const START_Y := 60.0
const TERRAIN_RINGS: Array[float] = [4.7, 7.0, 10.5, 17.0, 28.0, 44.0]
## The scenery a stage number gets (stage % 4): the same number always looks and drives the same.
const LOOKS: Array[String] = ["rally_dusk", "rally_snow", "rally", "rally_night"]
const LOOK_NAMES := {"rally": "WOODS", "rally_snow": "SNOW", "rally_dusk": "DUSK", "rally_night": "NIGHT"}
const TREE_MODELS := "res://game/assets/models/trk02_"

var path := TrackPath.new()
var gen: RallyGen
var theme: Dictionary
var stage_seed: int = 1
var chunks: Array = []             ## live chunks: {"node", "s0", "s1", "index", "cap"}
var gates: PackedInt32Array = PackedInt32Array()       ## path sample index of every checkpoint laid so far (start of chunk 1, 2, ...)
var gate_sections: PackedFloat32Array = PackedFloat32Array()   ## length of the section each gate closes
var chunks_built: int = 0
var _noise := FastNoiseLite.new()
var _mats: Dictionary = {}
var _last_len: float = 0.0


static func look_for(seed_value: int) -> String:
	return LOOKS[posmod(seed_value, LOOKS.size())]


func setup(theme_in: Dictionary, seed_value: int) -> void:
	theme = theme_in
	stage_seed = seed_value
	rebuild()


## Back to the start of the same stage (retry).
func rebuild() -> void:
	for c: Dictionary in chunks:
		(c["node"] as Node).queue_free()
	chunks.clear()
	gates.clear()
	gate_sections.clear()
	path.clear()
	chunks_built = 0
	gen = RallyGen.new(stage_seed)
	_noise.seed = stage_seed
	_noise.frequency = 0.004
	ensure(0.0)


## Keep the road laid AHEAD_M in front of `player_s` and drop what is far behind. Returns true if a
## chunk was added.
func ensure(player_s: float) -> bool:
	var added := false
	while path.length < player_s + AHEAD_M:
		_add_chunk()
		added = true
	while chunks.size() > 2 and float(chunks[0]["s1"]) < player_s - BEHIND_M:
		(chunks[0]["node"] as Node).queue_free()
		chunks.remove_at(0)
		((chunks[0]["cap"] as CollisionShape3D)).set_deferred("disabled", false)   # the road now ends here: wall it off
	return added


func set_shade(strength: float, rail: float = 0.0) -> void:
	if _mats.has("road"):
		(_mats["road"] as ShaderMaterial).set_shader_parameter("rail_cast", rail)
	for key: String in ["road", "terrain"]:
		if _mats.has(key):
			(_mats[key] as ShaderMaterial).set_shader_parameter("shade_strength", strength)


func _add_chunk() -> void:
	var segs := gen.next_chunk()
	var first := path.count() == 0
	var start := Vector3(0, START_Y, 0) if first else path.positions[path.count() - 1]
	var cp := TrackPath.from_segments(segs, start, 0.0 if first else path.end_heading())
	cp.uv_offset = path.length
	var node := Node3D.new()
	node.name = "Chunk%d" % chunks_built
	add_child(node)
	var hw := TrackCatalog.ROAD_WIDTH * 0.5
	TrackBuilder._road(node, cp, hw, theme, DEF)
	TrackBuilder._rails(node, cp, theme)
	TrackBuilder._collision(node, cp, false)
	var signs := TrackBuilder.SignVerge.new()
	TrackBuilder._chevrons(node, cp, float(theme.get("chevron_radius", 40.0)), {}, signs)
	# One shared road / terrain material for the whole stage (the shadow fallback is switched on it).
	var road := node.get_node("Road") as MeshInstance3D
	if not _mats.has("road"):
		_mats["road"] = road.material_override
		# Keep the guide on the shared material as old chunks are retired.
		set_meta("road_material", road.material_override)
	road.material_override = _mats["road"]
	_scenery(node, cp, chunks_built, signs)
	if first:
		TrackBuilder._gantry(node, cp, 30.0, "start", "START  起點")
	else:
		TrackBuilder._gantry(node, cp, 1.0, "checkpoint", "CHECKPOINT  檢查站", signs)
		gates.append(path.count() - 1)
		gate_sections.append(float(chunks[chunks.size() - 1]["s1"]) - float(chunks[chunks.size() - 1]["s0"]) if not chunks.is_empty() else _last_len)
	_last_len = cp.length
	var cap := _back_cap(node, cp)
	cap.disabled = not first
	chunks.append({"node": node, "s0": path.length, "s1": path.length + cp.length, "index": chunks_built, "cap": cap})
	path.append_from(cp)
	chunks_built += 1


func _back_cap(node: Node3D, cp: TrackPath) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.name = "BackCap"
	var c := cp.positions[0]
	var r := cp.right(0) * TrackBuilder.COLLISION_HALF_WIDTH
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(PackedVector3Array([c - r + Vector3.DOWN, c - r + Vector3.UP * 2.2, c + r + Vector3.DOWN, c + r + Vector3.DOWN, c - r + Vector3.UP * 2.2, c + r + Vector3.UP * 2.2]))
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	node.add_child(body)
	return cs


## How far the roadside may reach on `side` (+1 right, -1 left) at sample i: on the inside of a bend
## it stops short of the bend's centre, or the strip would fold over itself.
static func reach(cp: TrackPath, i: int, side: float, want: float) -> float:
	var k := 0.0
	for j in range(maxi(0, i - 12), mini(cp.count(), i + 13)):
		var kj := cp.curvature[j] * -side              # > 0 when this side is the inside
		k = maxf(k, kj)
	return want if k <= 0.0 else minf(want, 0.8 / k)


func _ground_y(c: Vector3, p: Vector3, lat: float, side: float) -> float:
	# Hillside: the land tilts across the road (which way and how much drifts along the stage) with
	# some roll to it; flat next to the road.
	var f := smoothstep(4.7, 12.0, lat)
	var tilt := _noise.get_noise_2d(p.x * 0.6, p.z * 0.6) * 0.34
	var bumps := _noise.get_noise_2d(p.x * 9.0 + 300.0, p.z * 9.0) * 1.6
	return c.y - 0.06 + f * (side * tilt * (lat - 4.7) + bumps)


func _scenery(node: Node3D, cp: TrackPath, index: int, signs: TrackBuilder.SignVerge) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([stage_seed, index])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var big: Array[Transform3D] = []
	var small: Array[Transform3D] = []
	var bush: Array[Transform3D] = []
	var cols := {"big": [] as Array[Color], "small": [] as Array[Color], "bush": [] as Array[Color]}
	for side: float in [-1.0, 1.0]:
		var prev: Array = []
		for i in cp.count():
			var c := cp.positions[i]
			var r := cp.right(i) * side
			var row: Array = []
			var lim := reach(cp, i, side, TERRAIN_RINGS[TERRAIN_RINGS.size() - 1])
			for k in TERRAIN_RINGS.size():
				var lat := minf(TERRAIN_RINGS[k], maxf(lim, TERRAIN_RINGS[0] + 0.3 * k))
				var p := c + r * lat
				p.y = _ground_y(c, p, lat, side)
				row.append(p)
			if not prev.is_empty():
				for k in TERRAIN_RINGS.size() - 1:
					var a: Vector3 = prev[k]
					var b: Vector3 = prev[k + 1]
					var c2: Vector3 = row[k]
					var d: Vector3 = row[k + 1]
					var grass := smoothstep(4.8, 6.4, TERRAIN_RINGS[k] + 0.8)
					var col := Color(0.36, 0.31, 0.24, grass)
					var quad: Array = [a, c2, b, b, c2, d] if side > 0.0 else [a, b, c2, b, d, c2]
					for v: Vector3 in quad:
						st.set_color(col)
						st.add_vertex(v)
			prev = row
			# roadside planting: bushes close in, trees behind them
			for n in 2:
				var lat := rng.randf_range(6.2, 40.0)
				if lat > lim - 1.0:
					continue
				var p := c + r * lat + cp.forward(i) * rng.randf_range(-1.0, 1.0)
				p.y = _ground_y(c, c + r * lat, lat, side) - 0.1
				var yaw := Basis(Vector3.UP, rng.randf() * TAU)
				var tint := _leaf_tint(rng)
				if lat < 8.5:
					var shrub := Transform3D(yaw.scaled(Vector3.ONE * rng.randf_range(0.75, 1.05)), p)
					bush.append(signs.trim(shrub))
					(cols["bush"] as Array[Color]).append(tint)
				elif lat > 15.0 and rng.randf() < 0.6:        # big crowns stay back: they must not hang over the road
					big.append(Transform3D(yaw.scaled(Vector3.ONE * rng.randf_range(0.42, 0.72)), p))
					(cols["big"] as Array[Color]).append(tint)
				else:
					small.append(Transform3D(yaw.scaled(Vector3.ONE * rng.randf_range(2.1, 2.7)), p))
					(cols["small"] as Array[Color]).append(tint)
	st.generate_normals()
	var terrain := MeshInstance3D.new()
	terrain.name = "Terrain"
	terrain.mesh = st.commit()
	if not _mats.has("terrain"):
		var tm := ShaderMaterial.new()
		tm.shader = load("res://game/assets/shaders/terrain.gdshader")
		tm.set_shader_parameter("grass_tex", TrackBuilder.ph(theme["grass_tex"]))
		tm.set_shader_parameter("ground_tex", TrackBuilder.ph(theme["ground_tex"]))
		var gt: Color = theme["green_tint"]
		tm.set_shader_parameter("green_tint", Vector3(gt.r, gt.g, gt.b))
		tm.set_shader_parameter("dapple", TrackBuilder.tex("dapple"))
		tm.set_shader_parameter("dry", float(theme.get("dry", 0.4)))
		tm.set_shader_parameter("snow", 1.0 if float(theme["frost"]) > 0.0 else 0.0)
		_mats["terrain"] = tm
		_mats["big"] = TrackBuilder._cutout(TrackBuilder.ph("imp_jacaranda_tree.png"), 0.74, 0.38, theme)
		_mats["small"] = TrackBuilder._cutout(TrackBuilder.ph("imp_island_tree_02.png"), 0.74, 0.38, theme)
	terrain.material_override = _mats["terrain"]
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(terrain)
	for def: Array in [["trees", "Trees", big, "big", "big", true], ["trees_b", "TreesB", small, "small", "small", true], ["bushes", "Bushes", bush, "bush", "small", false]]:
		var xf: Array[Transform3D] = def[2]
		if xf.is_empty() or not ResourceLoader.exists(TREE_MODELS + String(def[0]) + ".res"):
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = (load(TREE_MODELS + String(def[0]) + ".res") as TreeField).mesh
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, xf[i])
			mm.set_instance_color(i, (cols[def[3]] as Array[Color])[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = def[1]
		mmi.multimesh = mm
		mmi.material_override = _mats[def[4]]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if def[5] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mmi)


static func _leaf_tint(rng: RandomNumberGenerator) -> Color:
	var t := rng.randf_range(0.78, 1.18)
	if rng.randf() < 0.07:
		return Color(1.7 * t, 1.0 * t, 0.5 * t)
	return Color(t * rng.randf_range(0.9, 1.05), t, t * rng.randf_range(0.8, 1.0))
