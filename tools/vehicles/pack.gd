extends SceneTree
## Import the local, little-endian C++ export into the game's existing
## single-shell scene format with independent wheels. No procedural work in the Web game.
const FOLDER := "res://game/assets/models/cars/"
const CARS := ["coupe", "muscle", "sedan", "hyper", "pod", "liner", "tofu",
	"sprint", "roadster", "apex", "vector", "kart", "formula", "grandprix", "moto"]
const TRAFFIC := ["traffic_a", "traffic_b", "liftback"]
var street := OS.get_environment("TOUGE_TRAFFIC_ONLY") == "1"
var models: Array = TRAFFIC if street else CARS
var checking := OS.get_environment("TOUGE_CHECK_SCENES") == "1"
var folder := FOLDER if checking else OS.get_environment("TOUGE_SCENE_DIR")
var materials := {}
var failed := false


func _initialize() -> void:
	var src := OS.get_environment("TOUGE_MESH_DIR")
	if src.is_empty() or not DirAccess.dir_exists_absolute(src):
		push_error("Set TOUGE_MESH_DIR to the compiled mesh directory")
		quit(1)
		return
	if not checking and (folder.is_empty() or not DirAccess.dir_exists_absolute(folder)):
		push_error("TOUGE_SCENE_DIR must be an existing staging directory")
		quit(1)
		return
	for id: String in models:
		_pack(src.path_join(id + ".meshbin"))
		if failed:
			break
	quit(1 if failed else 0)


func _read_mesh(f: FileAccess) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = f.get_pascal_string()
	mi.position = Vector3(f.get_float(), f.get_float(), f.get_float())
	var mesh := ArrayMesh.new()
	for si in f.get_32():
		var role := f.get_pascal_string()
		var count := f.get_32()
		var total := f.get_32()
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = f.get_buffer(count * 12).to_vector3_array()
		data[Mesh.ARRAY_NORMAL] = f.get_buffer(count * 12).to_vector3_array()
		var colours := PackedColorArray()
		colours.resize(count)
		for i in count:
			colours[i] = Color.hex((f.get_32() << 8) | 255)
		data[Mesh.ARRAY_COLOR] = colours
		data[Mesh.ARRAY_TEX_UV] = f.get_buffer(count * 8).to_vector2_array()
		data[Mesh.ARRAY_INDEX] = f.get_buffer(total * 4).to_int32_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		if not materials.has(role):
			var m := StandardMaterial3D.new()
			m.resource_name = role
			materials[role] = m
		mesh.surface_set_material(si, materials[role])
	mi.mesh = mesh
	return mi


func _same_mesh(a: Mesh, b: Mesh) -> bool:
	if a == null or b == null or a.get_surface_count() != b.get_surface_count():
		return false
	for i in a.get_surface_count():
		if a.surface_get_material(i).resource_name != b.surface_get_material(i).resource_name:
			return false
		var src := a.surface_get_arrays(i)
		var dst := b.surface_get_arrays(i)
		for attr in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX, Mesh.ARRAY_COLOR]:
			if src[attr] != dst[attr]:
				return false
	return true


func _matches(scene_path: String, caster_path: String, body: Node3D, caster: Mesh) -> bool:
	var saved := load(scene_path) as PackedScene
	if saved == null or not _same_mesh(caster, load(caster_path) as Mesh):
		return false
	var actual := saved.instantiate() as Node3D
	var ok: bool = actual.get_meta("street", false) == street and actual.get_child_count() == body.get_child_count() and actual.get_meta("coachwork", 0) == 1
	ok = ok and actual.get_meta("wheel_radius", 0.0) == body.get_meta("wheel_radius")
	ok = ok and actual.has_meta("race_film") == body.has_meta("race_film")
	if body.has_meta("race_film"):
		ok = ok and _same_mesh(body.get_meta("race_film"), actual.get_meta("race_film"))
	ok = ok and body.has_meta("popups") == actual.has_meta("popups")
	if body.has_meta("popups"):
		ok = ok and _same_mesh(body.get_meta("popups"), actual.get_meta("popups"))
		ok = ok and actual.get_meta("hinge", null) == body.get_meta("hinge")
		ok = ok and actual.get_meta("lower_by", null) == body.get_meta("lower_by")
	for expected: MeshInstance3D in body.get_children():
		var part := actual.get_node_or_null(NodePath(expected.name)) as MeshInstance3D
		ok = ok and part != null and part.transform == expected.transform and _same_mesh(expected.mesh, part.mesh)
	actual.free()
	return ok


func _pack(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_32() != 0x43524732:
		push_error("Invalid geometry")
		failed = true
		return
	var id := f.get_pascal_string()
	if not id in models or path.get_file() != id + ".meshbin":
		push_error("Unexpected vehicle")
		failed = true
		return
	var root_car := Node3D.new()
	root_car.name = "Coachwork"
	root_car.set_meta("plain", true)
	root_car.set_meta("wheel_radius", f.get_float())
	root_car.set_meta("coachwork", 1)
	materials.clear()
	var triangles := 0
	var shadow: Mesh
	var parts := ["Body", "FL", "FR", "RL", "RR", "Caster"]
	if id == "moto":
		parts = ["Body", "FL", "RL", "Caster"]
	elif street:
		root_car.set_meta("street", true)
	else:
		parts.append("Popups" if id == "tofu" else "RaceFilm")
	for name_expected: String in parts:
		var part := _read_mesh(f)
		if part.name != name_expected or part.mesh.get_surface_count() < 1:
			failed = true
		if part.name == "Caster":
			shadow = part.mesh
			part.free()
		elif part.name == "Popups":
			triangles += int(part.mesh.get_faces().size() / 3)
			root_car.set_meta("popups", part.mesh)
			root_car.set_meta("hinge", part.position)
			root_car.set_meta("lower_by", f.get_float())
			part.free()
		elif part.name == "RaceFilm":
			triangles += int(part.mesh.get_faces().size() / 3)
			root_car.set_meta("race_film", part.mesh)
			part.free()
		else:
			triangles += int(part.mesh.get_faces().size() / 3)
			root_car.add_child(part)
			part.owner = root_car
	if street and (triangles > 6500 or shadow.get_faces().size() > 800 * 3):
		failed = true
	if f.get_position() != f.get_length() or triangles > 90000:
		failed = true
	f.close()
	var scene := PackedScene.new()
	var scn := folder.path_join(id + ".scn")
	var caster := folder.path_join(id + "_shadow.res")
	if not failed and not checking:
		failed = scene.pack(root_car) != OK or ResourceSaver.save(scene, scn, ResourceSaver.FLAG_COMPRESS) != OK
		failed = failed or ResourceSaver.save(shadow, caster, ResourceSaver.FLAG_COMPRESS) != OK
	if failed or not _matches(scn, caster, root_car, shadow):
		push_error("Mismatched vehicle geometry or materials for " + id)
		failed = true
	print(id, "  ", triangles, " triangles  ", materials.keys())
	root_car.free()
