extends SceneTree
## The library keeps mesh names and packed array surfaces. No storage buffers
## or scene duplication in the browser. One loaded library serves each route.

const CITY := "res://game/assets/models/city_forms.res"
const PORT := "res://game/assets/models/harbour.res"


func _initialize() -> void:
	var data := OS.get_environment("DISTRICT_DATA")
	if not _pack(data, CITY, 13) or not _pack(data + ".port", PORT, 5):
		quit(1)
		return
	print("PASS district. Nine building profiles, four shops, five distant silhouettes reloaded and verified.")
	quit()


func _pack(path: String, asset: String, count: int) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var library := MeshLibrary.new()
	var n := 0
	while file.get_position() < file.get_length():
		var label := file.get_32()
		var vc := file.get_32()
		var ic := file.get_32()
		if label > 48 or label < 1 or vc < 12 or vc > 12000 or ic < 18 or ic > 24000 or ic % 3 != 0:
			return false
		var key := file.get_buffer(label).get_string_from_ascii()
		var raw := file.get_buffer(vc * 40).to_float32_array()
		var indices := file.get_buffer(ic * 4).to_int32_array()
		if raw.size() != vc * 10 or indices.size() != ic:
			return false
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uv := PackedVector2Array()
		var finish := PackedVector2Array()
		for i in range(0, raw.size(), 10):
			var p := Vector3(raw[i], raw[i + 1], raw[i + 2])
			var normal := Vector3(raw[i + 3], raw[i + 4], raw[i + 5])
			if not normal.is_normalized() or not p.is_finite() or p.abs()[p.abs().max_axis_index()] > 0.5001:
				return false
			points.append(p)
			normals.append(normal)
			uv.append(Vector2(raw[i + 6], raw[i + 7]))
			finish.append(Vector2(raw[i + 8], raw[i + 9]))
		for i in range(0, indices.size(), 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			if mini(a, mini(b, c)) < 0 or maxi(a, maxi(b, c)) >= vc:
				return false
			var face := (points[c] - points[a]).cross(points[b] - points[a]).normalized()
			if face.dot(normals[a]) < 0.99:
				printerr("Inconsistent winding at ", key, " triangle ", i / 3)
				return false
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = finish
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.resource_name = key
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if mesh.get_surface_count() != 1:
			return false
		library.create_item(n)
		library.set_item_name(n, key)
		library.set_item_mesh(n, mesh)
		n += 1
	if n != count:
		return false
	if OS.get_environment("DISTRICT_WRITE") == "1":
		if ResourceSaver.save(library, asset, ResourceSaver.FLAG_COMPRESS) != OK:
			return false
	var actual := ResourceLoader.load(asset, "", ResourceLoader.CACHE_MODE_IGNORE) as MeshLibrary
	if not actual or actual.get_item_list() != library.get_item_list():
		return false
	for i in n:
		var a := library.get_item_mesh(i)
		var b := actual.get_item_mesh(i)
		if a.resource_name != b.resource_name or a.surface_get_arrays(0) != b.surface_get_arrays(0):
			return false
	return true
