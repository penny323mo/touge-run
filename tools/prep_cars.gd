extends SceneTree
## Converts CC0 low-poly car models (Quaternius, via poly.pizza — see licenses/LICENSE_LEDGER.md) into
## the layout CarVisualBuilder expects: front = -Z, metres, wheels resting on y = 0, origin midway
## between the axles; one mesh per wheel centred on its hub; angle-smoothed normals (the sources are
## flat shaded). Sources live outside the repo in ../_toolchain/assets_src/cars/.
##   godot --headless --path . --script tools/prep_cars.gd

const SRC := "../_toolchain/assets_src/cars/"
const OUT := "res://game/assets/models/cars/"
## id -> [source file, target length (m), optional width factor (default NARROW)]
const CARS: Dictionary = {
	"traffic_a": ["quaternius_sports_car.glb", 4.3],      # traffic only since 2026-11-16 (was STREET SEDAN)
	"traffic_b": ["quaternius_sports.glb", 4.6],          # traffic only (was V8 MUSCLE)
	"hatch": ["quaternius_car_hatch.glb", 4.1, 0.80],      # compact car: the source is short and wide, narrowed more
}
const NARROW := 0.93
const SMOOTH_COS := 0.80          # faces within ~37° of each other share a smooth edge


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	for id: String in CARS:
		_prep(id, CARS[id][0], CARS[id][1], CARS[id][2] if (CARS[id] as Array).size() > 2 else NARROW)
	quit()


func _prep(id: String, file: String, target_len: float, narrow: float) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var abs_path := ProjectSettings.globalize_path("res://").path_join(SRC).path_join(file).simplify_path()
	if doc.append_from_file(abs_path, st) != OK:
		push_error("cannot load " + abs_path)
		return
	var model := doc.generate_scene(st) as Node3D
	root.add_child(model)

	# Gather triangles per part and material, in world space, turned so the nose points to -Z.
	var turn := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var parts: Dictionary = {}       # part -> Array of {mat, verts, uvs, normals}
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		var role := "body"
		if nm.contains("Back"):
			role = "rear"
		elif nm.contains("Front") and nm.contains("Wheel"):
			role = "front"
		var xf := turn * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var uv: Variant = arr[Mesh.ARRAY_TEX_UV]
			var idx: Variant = arr[Mesh.ARRAY_INDEX]
			var order: PackedInt32Array = idx if idx != null else PackedInt32Array(range(v.size()))
			var tv := PackedVector3Array()
			var tn := PackedVector3Array()
			var tu := PackedVector2Array()
			for i in order:
				tv.append(xf * v[i])
				tn.append((xf.basis * nrm[i]).normalized())
				tu.append((uv as PackedVector2Array)[i] if uv != null else Vector2.ZERO)
			var chunk := {"mat": mi.mesh.surface_get_material(s), "v": tv, "n": tn, "uv": tu}
			if role == "front":
				role = "front_%d" % parts.size()      # each front wheel is its own mesh
			if not parts.has(role):
				parts[role] = []
			(parts[role] as Array).append(chunk)
	# Rear wheels come as one mesh: split by side.
	var wheels: Dictionary = {}      # name -> Array of chunks
	for key: String in parts:
		if key.begins_with("front_"):
			var cx := _centre(parts[key]).x
			wheels["FL" if cx < 0.0 else "FR"] = parts[key]
	for side: String in ["RL", "RR"]:
		var out: Array = []
		for ch: Dictionary in parts.get("rear", []):
			var v: PackedVector3Array = ch["v"]
			var n: PackedVector3Array = ch["n"]
			var uv: PackedVector2Array = ch["uv"]
			var ov := PackedVector3Array()
			var on := PackedVector3Array()
			var ou := PackedVector2Array()
			for t in range(0, v.size(), 3):
				var c := (v[t] + v[t + 1] + v[t + 2]) / 3.0
				if (c.x < 0.0) == (side == "RL"):
					for k in 3:
						ov.append(v[t + k])
						on.append(n[t + k])
						ou.append(uv[t + k])
			if not ov.is_empty():
				out.append({"mat": ch["mat"], "v": ov, "n": on, "uv": ou})
		wheels[side] = out

	# Normalise: scale to the target length, origin between the axles on the ground.
	var body_box := _bounds(parts["body"])
	var k := target_len / body_box.size.z
	var front_c := (_centre(wheels["FL"]) + _centre(wheels["FR"])) * 0.5
	var rear_c := (_centre(wheels["RL"]) + _centre(wheels["RR"])) * 0.5
	var ground := _bounds(wheels["FL"]).position.y
	var origin := Vector3(0.0, ground, (front_c.z + rear_c.z) * 0.5)
	# The sources are toy-wide (over 2 m at a real length): narrow them a little.
	var sc := Vector3(k * narrow, k, k)
	var norm := Transform3D(Basis.IDENTITY.scaled(sc), -origin * sc)

	var scene_root := Node3D.new()
	scene_root.name = id
	var mats: Dictionary = {}
	var body := _mesh_from(parts["body"], norm, Vector3.ZERO, mats)
	body.name = "Body"
	scene_root.add_child(body)
	body.owner = scene_root
	var wheel_radius := 0.0
	for wn: String in ["FL", "FR", "RL", "RR"]:
		var hub := norm * _centre(wheels[wn])
		var w := _mesh_from(wheels[wn], norm, hub, mats)
		w.name = wn
		w.position = hub
		scene_root.add_child(w)
		w.owner = scene_root
		wheel_radius = w.get_aabb().size.y * 0.5
	scene_root.set_meta("wheelbase", absf(front_c.z - rear_c.z) * k)
	scene_root.set_meta("wheel_radius", wheel_radius)
	scene_root.set_meta("length", body_box.size.z * k)
	scene_root.set_meta("width", body_box.size.x * k * narrow)
	var ps := PackedScene.new()
	ps.pack(scene_root)
	var err := ResourceSaver.save(ps, OUT + id + ".scn")
	var tris := 0
	for key: String in parts:
		for ch: Dictionary in parts[key]:
			tris += (ch["v"] as PackedVector3Array).size() / 3
	print("%s  %s  length %.2f  width %.2f  wheelbase %.2f  wheel r %.3f  tris %d  materials %s" % [
		"OK" if err == OK else "FAILED", id, body_box.size.z * k, body_box.size.x * k * narrow, absf(front_c.z - rear_c.z) * k, wheel_radius, tris, str(mats.keys())])
	model.free()
	scene_root.free()


static func _bounds(chunks: Array) -> AABB:
	var box := AABB()
	var first := true
	for ch: Dictionary in chunks:
		for p: Vector3 in ch["v"]:
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	return box


static func _centre(chunks: Array) -> Vector3:
	return _bounds(chunks).get_center()


## One MeshInstance3D with a surface per source material; vertices moved by `xf` then re-centred on `pivot`.
static func _mesh_from(chunks: Array, xf: Transform3D, pivot: Vector3, mats: Dictionary) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for ch: Dictionary in chunks:
		var v := PackedVector3Array()
		for p: Vector3 in ch["v"]:
			v.append(xf * p - pivot)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = _smooth_normals(v, ch["n"])
		arrays[Mesh.ARRAY_TEX_UV] = ch["uv"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var src := ch["mat"] as BaseMaterial3D
		var key := src.resource_name
		if not mats.has(key):
			var m := StandardMaterial3D.new()
			m.resource_name = key
			m.albedo_color = src.albedo_color
			m.albedo_texture = src.albedo_texture
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST if src.albedo_texture != null else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			mats[key] = m
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[key])
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi


## Per-corner normals averaged over the faces that meet at the same point and face roughly the same
## way (area weighted): curved panels shade smoothly, creases and panel edges stay sharp.
static func _smooth_normals(v: PackedVector3Array, old: PackedVector3Array) -> PackedVector3Array:
	var face_n: Array[Vector3] = []          # area-weighted
	var at: Dictionary = {}                  # snapped position -> Array of face indices
	for t in range(0, v.size(), 3):
		var n := (v[t + 1] - v[t]).cross(v[t + 2] - v[t])
		if n.dot(old[t] + old[t + 1] + old[t + 2]) < 0.0:
			n = -n
		face_n.append(n)
		for k in 3:
			var key := Vector3i((v[t + k] * 2000.0).round())
			if not at.has(key):
				at[key] = []
			(at[key] as Array).append(t / 3)
	var out := PackedVector3Array()
	out.resize(v.size())
	for t in range(0, v.size(), 3):
		var fn := face_n[t / 3].normalized()
		for k in 3:
			var sum := Vector3.ZERO
			for f: int in at[Vector3i((v[t + k] * 2000.0).round())]:
				if face_n[f].normalized().dot(fn) >= SMOOTH_COS:
					sum += face_n[f]
			out[t + k] = sum.normalized() if sum.length_squared() > 1e-12 else fn
	return out
