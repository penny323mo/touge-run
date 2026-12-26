extends SceneTree
## Read only catalogue geometry. Shadow data is produced outside the project and
## installed only after every generated tile has been reloaded and checked.

var work := OS.get_environment("TOUGE_SUN_STAGE")
var error := false


func _initialize() -> void:
	if work.is_empty():
		quit(1)
		return
	var writing := OS.get_environment("TOUGE_SUN_MODE") == "pack"
	if not writing:
		var library := load(Grove.LIBRARY) as MeshLibrary
		var image := Image.new()
		if image.load_png_from_buffer(library.get_meta("atlas_png")) != OK:
			quit(1)
			return
		var file := FileAccess.open(work.path_join("branches"), FileAccess.WRITE)
		file.store_32(image.get_width())
		file.store_32(image.get_height())
		file.store_buffer(image.get_data())
		file.store_32(library.get_item_list().size())
		for id in library.get_item_list():
			var mesh := library.get_item_mesh(id)
			var arrays := mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			file.store_32(points.size())
			file.store_32(faces.size())
			file.store_buffer(points.to_byte_array())
			file.store_buffer(uv.to_byte_array())
			file.store_buffer(faces.to_byte_array())
		file.close()
	for course: Dictionary in TrackCatalog.every():
		var key := TrackCatalog.file_key(course)
		var path := TrackCatalog.build_path(course)
		if writing:
			for time: String in ["day", "dusk", "dawn"]:
				_pack(key + "_sun_" + time, path.length)
		else:
			_geometry(course, key, path)
	print("Sunlight ", "packed" if writing else "geometry", " for ", TrackCatalog.every().size(), " courses")
	quit(1 if error else 0)


func _geometry(course: Dictionary, key: String, path: TrackPath) -> void:
	var out := FileAccess.open(work.path_join(key + ".course"), FileAccess.WRITE)
	out.store_float(path.length)
	for time: String in ["day", "dusk", "dawn"]:
		var preset := TrackTheme.with_conditions(course["theme"], time, "")
		out.store_buffer(PackedVector3Array([TrackTheme.sun_direction(preset)]).to_byte_array())
	out.store_32(path.count())
	for i in path.count():
		out.store_buffer(PackedVector3Array([path.positions[i], path.right(i)]).to_byte_array())
	for name: String in ["trees", "trees_b", "buildings"]:
		var file := "res://game/assets/models/%s_%s.res" % [key, name]
		if not ResourceLoader.exists(file):
			out.store_32(0)
			continue
		var field := load(file) as TreeField
		var district := "res://game/assets/models/%s_street.res" % key
		if name == "buildings" and ResourceLoader.exists(district):
			var survey := load(district) as StreetSurvey
			out.store_32(field.instance_count() + survey.infill.instance_count())
			out.store_buffer(field.transforms.to_byte_array())
			out.store_buffer(survey.infill.transforms.to_byte_array())
			continue
		out.store_32(field.instance_count())
		if name != "buildings":
			var kind := Grove.species(key, name == "trees")
			field = Grove.survey(load(Grove.LIBRARY) as MeshLibrary, field, key, name == "trees")
			out.store_32(kind)
		out.store_buffer(field.transforms.to_byte_array())
	# Simple opaque shafts, using the same pole layout as the actual course.
	var poles := PassScenery.posts(course, path)
	out.store_32(poles.size())
	for i in poles:
		var xf := PassScenery.anchor(path, i)
		var base := xf.origin + Vector3.UP * 4.1
		out.store_buffer(PackedVector3Array([xf.basis.x * 0.21, Vector3.UP * 8.2, xf.basis.z * 0.21, base]).to_byte_array())
	out.close()


func _pack(label: String, length: float) -> void:
	var data := FileAccess.get_file_as_bytes(work.path_join(label + ".raw"))
	var width := RoadSun.width_for(length)
	if data.size() != width * RoadSun.HEIGHT:
		push_error("Invalid sunlight map size for " + label)
		error = true
		return
	var image := Image.create_from_data(width, RoadSun.HEIGHT, false, Image.FORMAT_R8, data)
	var file := work.path_join(label + ".res")
	# Keep unchanged imported resources byte-identical, including their UIDs.
	var dest := "res://game/assets/models/" + label + ".res"
	if ResourceLoader.exists(dest):
		var previous := load(dest) as Image
		if previous != null and previous.get_size() == image.get_size() and previous.get_format() == image.get_format() and previous.get_data() == data:
			return
	if OS.get_environment("TOUGE_SUN_CHECK") == "1":
		push_error("Rebake " + label)
		error = true
		return
	if ResourceSaver.save(image, file, ResourceSaver.FLAG_COMPRESS) != OK:
		error = true
		return
	var check := load(file) as Image
	if check == null or check.get_data() != data:
		push_error("Sunlight roundtrip failed for " + label)
		error = true
