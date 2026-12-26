extends SceneTree

const OUT := "res://game/assets/models/grove.res"
const CRAGS := "res://game/assets/textures/crags.res"
var stage := OS.get_environment("GROVE_STAGE")


func _initialize() -> void:
	if stage.is_empty():
		quit(1)
		return
	if OS.get_environment("GROVE_PACK") == "1":
		quit(0 if _pack() and _crags() else 1)
		return
	var files := [
		stage.path_join("fir_tree_01_twig_diff_1k.png"),
		stage.path_join("fir_tree_01_twig_alpha_1k.png"),
		stage.path_join("fir_tree_01_bark_diff_1k.jpg"),
		ProjectSettings.globalize_path("res://game/assets/textures/ph/imp_jacaranda_tree.png")]
	var raw := FileAccess.open(stage.path_join("raw"), FileAccess.WRITE)
	for file in files:
		var src := Image.load_from_file(file)
		if src == null:
			quit(1)
			return
		src.convert(Image.FORMAT_RGBA8)
		raw.store_32(src.get_width())
		raw.store_32(src.get_height())
		raw.store_buffer(src.get_data())
	raw.close()
	quit(0 if _sites(null) else 1)


## The two stages walk the same immutable catalogue in the same order.
## Input poses come from the original survey, never the previous compiler run.
func _sites(lib: MeshLibrary) -> bool:
	var output := lib == null
	var file := FileAccess.open(stage.path_join("sites" if output else "spreads"), FileAccess.WRITE if output else FileAccess.READ)
	if file == null:
		return false
	var rows := {}
	if output:
		file.store_32(TrackCatalog.every().size())
	for course: Dictionary in TrackCatalog.every():
		var key := TrackCatalog.file_key(course)
		if output:
			var route := TrackCatalog.build_path(course)
			file.store_32(route.count())
			file.store_buffer(route.positions.to_byte_array())
		for name: String in ["trees", "trees_b"]:
			var id := key + "_" + name
			var path := "res://game/assets/models/" + id + ".res"
			if not ResourceLoader.exists(path):
				if output:
					file.store_32(0)
				continue
			var base := load(path) as TreeField
			var count := base.instance_count()
			if output:
				file.store_32(count)
				if count == 0:
					continue
				file.store_32(Grove.species(key, name == "trees"))
				var scale := base.mesh.get_aabb().get_center().y * 2.0
				var poses := base.transforms.duplicate()
				for i in count:
					for axis in 9:
						poses[i * 12 + axis] *= scale
				file.store_buffer(poses.to_byte_array())
			else:
				var width := file.get_buffer(2 * count)
				if width.size() != 2 * count:
					return false
				rows[id] = width
	if not output:
		if file.get_position() != file.get_length():
			return false
		lib.set_meta("spreads", rows)
	file.close()
	return true


func _pack() -> bool:
	var lib := MeshLibrary.new()
	if not _sites(lib):
		return false
	var fd := FileAccess.open(stage.path_join("stand"), FileAccess.READ)
	if not fd:
		return false
	var atlas := Image.create_from_data(1024, 512, false, Image.FORMAT_RGBA8, fd.get_buffer(1024*512*4))
	lib.set_meta("atlas_png", atlas.save_png_to_buffer())
	if not OS.get_environment("GROVE_INSPECT").is_empty():
		atlas.save_png(OS.get_environment("GROVE_INSPECT"))
	for i in 4:
		var label: String = ["Crown", "Grove", "Cedar", "Fir"][i]
		var nv := fd.get_32()
		var ni := fd.get_32()
		if nv < 75 or nv > 2200 or ni > 1260 or ni % 3:
			return false
		var values := fd.get_buffer(nv*40).to_float32_array()
		var indices := fd.get_buffer(ni*4).to_int32_array()
		var pos := PackedVector3Array()
		var normal := PackedVector3Array()
		var uv := PackedVector2Array()
		var extra := PackedVector2Array()
		for offset in range(0,values.size(),10):
			var p := Vector3(values[offset],values[offset+1],values[offset+2])
			var n := Vector3(values[offset+3],values[offset+4],values[offset+5])
			if not p.is_finite() or not n.is_normalized() or p.y < -.04 or p.y > 1.15:
				return false
			pos.append(p)
			normal.append(n)
			uv.append(Vector2(values[offset+6], values[offset+7]))
			extra.append(Vector2(values[offset+8], values[offset+9]))
		for j in range(0,indices.size(),3):
			var a := pos[indices[j]]
			var b := pos[indices[j+1]]
			var c := pos[indices[j+2]]
			if (b-a).cross(c-a).length_squared() < 0.000000000001:
				printerr("Degenerate branch in ", label, " at ", j/3)
				return false
		var surface := []
		surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX] = pos
		surface[Mesh.ARRAY_NORMAL] = normal
		surface[Mesh.ARRAY_TEX_UV] = uv
		surface[Mesh.ARRAY_TEX_UV2] = extra
		surface[Mesh.ARRAY_INDEX] = indices
		var m := ArrayMesh.new()
		m.resource_name = label
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
		lib.create_item(i)
		lib.set_item_mesh(i,m)
		lib.set_item_name(i,label)
	if fd.get_position() != fd.get_length():
		return false
	fd.close()
	var write := OS.get_environment("GROVE_WRITE") == "1"
	var path := stage.path_join("grove.res") if write else OUT
	if write and ResourceSaver.save(lib, path, ResourceSaver.FLAG_COMPRESS) != OK:
		return false
	var built := ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE) as MeshLibrary
	if not built or built.get_item_list() != lib.get_item_list() or built.get_meta("spreads", {}) != lib.get_meta("spreads"):
		return false
	var image := Image.new()
	if image.load_png_from_buffer(built.get_meta("atlas_png")) != OK or atlas.get_data() != image.get_data():
		return false
	for i in 4:
		if lib.get_item_mesh(i).surface_get_arrays(0) != built.get_item_mesh(i).surface_get_arrays(0):
			return false
	if write and DirAccess.copy_absolute(path,ProjectSettings.globalize_path(OUT)) != OK:
		return false
	print("PASS four species, packed surfaces and leaf coverage round-trip")
	return true


## Two independent material masks. R is horizontal bedding, G is fractured
## rock. The shader projects each at a different geological scale.
func _crags() -> bool:
	var packed := Image.create(240, 240, false, Image.FORMAT_RG8)
	for name in ["cliff_side", "rock_face_04"]:
		var src := Image.load_from_file(stage.path_join(name + "_diff_1k.jpg"))
		if not src:
			return false
		src.resize(240, 240, Image.INTERPOLATE_LANCZOS)
		for y in 240:
			for x in 240:
				var value := src.get_pixel(x, y).get_luminance()
				var cell := packed.get_pixel(x, y)
				if name == "cliff_side":
					cell.r = clampf((value - 0.365) * 1.85 + 0.5, 0.0, 1.0)
				else:
					cell.g = clampf((value - 0.282) * 2.4 + 0.5, 0.0, 1.0)
				packed.set_pixel(x, y, cell)
	packed.generate_mipmaps()
	if OS.get_environment("GROVE_WRITE") == "1":
		if ResourceSaver.save(packed, CRAGS, ResourceSaver.FLAG_COMPRESS) != OK:
			return false
	var actual := ResourceLoader.load(CRAGS, "", ResourceLoader.CACHE_MODE_IGNORE) as Image
	return actual != null and actual.get_data() == packed.get_data()
