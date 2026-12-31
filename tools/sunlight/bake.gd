extends SceneTree
## Read only catalogue geometry. Shadow data is produced outside the project and
## installed only after every generated tile has been reloaded and checked.

var work := OS.get_environment("TOUGE_SUN_STAGE")
var error := false


func _initialize() -> void:
	if not work.is_absolute_path() or not DirAccess.dir_exists_absolute(work):
		push_error("Select an existing absolute TOUGE_SUN_STAGE directory")
		quit(1)
		return
	var mode := OS.get_environment("TOUGE_SUN_MODE")
	if mode not in ["export", "pack"]:
		push_error("Use TOUGE_SUN_MODE=export or pack")
		quit(1)
		return
	var courses: Array = [TrackCatalog.MACAU] if "--guia" in OS.get_cmdline_user_args() else TrackCatalog.every()
	if "--hong-kong" in OS.get_cmdline_user_args():
		courses = [TrackCatalog.HARBOUR, TrackCatalog.TWISK]
	if "--shuto" in OS.get_cmdline_user_args():
		courses = [TrackCatalog.SHUTO]
	var writing := mode == "pack"
	if not writing:
		var library := load(Grove.LIBRARY) as MeshLibrary
		var image := Image.new()
		if image.load_png_from_buffer(library.get_meta("atlas_png")) != OK:
			quit(1)
			return
		var file := FileAccess.open(work.path_join("branches"), FileAccess.WRITE)
		if file == null:
			push_error("Cannot write the grove atlas")
			quit(1)
			return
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
		_finish(file)
	for course: Dictionary in courses:
		var key := TrackCatalog.file_key(course)
		var path := TrackCatalog.build_path(course)
		if writing:
			for time: String in ["day", "dusk", "dawn"]:
				_pack(key + "_sun_" + time, path.length, RoadSun.tile_for(course))
		else:
			_geometry(course, key, path)
	print("Sunlight ", "packed" if writing else "geometry", " for ", courses.size(), " courses")
	quit(1 if error else 0)


func _geometry(course: Dictionary, key: String, path: TrackPath) -> void:
	var out := FileAccess.open(work.path_join(key + ".course"), FileAccess.WRITE)
	if out == null:
		push_error("Cannot export " + key)
		error = true
		return
	out.store_float(path.length)
	for time: String in ["day", "dusk", "dawn"]:
		var preset := TrackTheme.with_conditions(course["theme"], time, "")
		out.store_buffer(PackedVector3Array([TrackTheme.sun_direction(preset)]).to_byte_array())
	out.store_32(path.count())
	for i in path.count():
		out.store_buffer(PackedVector3Array([path.positions[i], path.right(i)]).to_byte_array())
	if TrackCatalog.measured_course(course):
		_survey(out, path, key)
		_finish(out)
		return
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
	_finish(out)


func _finish(out: FileAccess) -> void:
	out.flush()
	if out.get_error() != OK:
		push_error("Incomplete sunlight export " + out.get_path().get_file())
		error = true
	out.close()


func _survey(out: FileAccess, path: TrackPath, key: String) -> void:
	var prefix := "res://game/assets/models/%s_" % key
	var grove := load(prefix + "woods.res") as TreeField
	if grove == null or grove.instance_count() == 0 or grove.transforms.size() != grove.instance_count() * 12:
		push_error("Missing tree field for " + key)
		error = true
		return
	out.store_32(grove.instance_count())
	out.store_32(Grove.CROWN)
	out.store_buffer(grove.transforms.to_byte_array())
	out.store_32(0) # no second species
	var slabs := PackedVector3Array()
	if key == "trk15":
		var track := Node3D.new()
		var paddock := GuiaScenery._paddock(track, path)
		for group in paddock.values():
			for t: Transform3D in group:
				if minf(t.basis.x.length(), t.basis.z.length()) >= 1.4:
					slabs.append_array(PackedVector3Array([t.basis.x, t.basis.y, t.basis.z, t.origin]))
		track.free()
		if slabs.is_empty():
			push_error("Missing Guia pit slabs")
			error = true
			return
	out.store_32(slabs.size() / 4)
	out.store_buffer(slabs.to_byte_array())
	out.store_32(0) # no standard-course posts
	out.store_buffer("GSA1".to_ascii_buffer())
	var layers := [["district"], ["landmarks"], ["terrain"]]
	if key == "trk16":
		layers[0].append("structures")
		layers[0].append("viaduct")
		layers[1].append("tunnel")
	if key == "trk18":
		layers[0].append("deck")
		layers[1].append("bores")
	for group: Array in layers:
		var meshes: Array[ArrayMesh] = []
		for layer: String in group:
			var lib := load(prefix + layer + ".res") as MeshLibrary
			if lib == null or lib.get_item_list().is_empty():
				push_error("Missing " + key + " " + layer)
				error = true
				return
			for id in lib.get_item_list():
				meshes.append(lib.get_item_mesh(id) as ArrayMesh)
		out.store_32(meshes.size())
		for mesh: ArrayMesh in meshes:
			if mesh == null or mesh.get_surface_count() == 0:
				push_error("Missing mesh in " + key)
				error = true
				return
			out.store_32(mesh.get_surface_count())
			for surface in mesh.get_surface_count():
				if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
					push_error("Non-triangle surface in " + key)
					error = true
					return
				var arrays := mesh.surface_get_arrays(surface)
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var indices := PackedInt32Array()
				if arrays[Mesh.ARRAY_INDEX] != null:
					indices = arrays[Mesh.ARRAY_INDEX]
				out.store_32(points.size())
				out.store_32(indices.size())
				out.store_buffer(points.to_byte_array())
				if not indices.is_empty():
					out.store_buffer(indices.to_byte_array())
	print(key, " road casters ", grove.instance_count(), " trees and ", slabs.size() / 4, " pit slabs plus city and terrain")


func _pack(label: String, length: float, tile: Vector2i) -> void:
	var data := FileAccess.get_file_as_bytes(work.path_join(label + ".raw"))
	var width := RoadSun.width_for(length,tile)
	if data.size() != width * tile.y:
		push_error("Invalid sunlight map size for " + label)
		error = true
		return
	var image := Image.create_from_data(width, tile.y, false, Image.FORMAT_R8, data)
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
	if check == null or check.get_size() != image.get_size() or check.get_format() != Image.FORMAT_R8 or check.get_data() != data:
		push_error("Sunlight roundtrip failed for " + label)
		error = true
