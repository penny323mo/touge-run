extends SceneTree
## Bake with tools/guia/light_field.cpp. Read the shipped geometry so both
## directions, modelled podiums and hand-built pit roofs share one skyline.
var harbour := "--harbour" in OS.get_cmdline_user_args()
var size := Vector2i(1536, 1536) if harbour else Vector2i(1536, 896)
var origin := Vector2(-358, -1199) if harbour else Vector2(-800, -1544)
var pitch := 1.0 if harbour else 1.5
var prefix := "res://game/assets/models/trk16_" if harbour else GuiaScenery.PREFIX
var dest := prefix + "light.res"
var work := OS.get_environment("GUIA_LIGHT_DIR")
var out: FileAccess


func _initialize() -> void:
	if not work.is_absolute_path() or not DirAccess.dir_exists_absolute(work):
		push_error("Set GUIA_LIGHT_DIR to an empty scratch directory")
		quit(1)
		return
	if "--pack" in OS.get_cmdline_user_args():
		var chart := StreetSurvey.new()
		chart.uv = Vector4(origin.x, origin.y, 1.0 / (size.x * pitch), 1.0 / (size.y * pitch))
		for key: String in ["roofs", "pavement"]:
			var data := FileAccess.get_file_as_bytes(work.path_join(key + ".rgba"))
			if data.size() != size.x * size.y * 4:
				push_error("Invalid lighting image " + key)
				quit(1)
				return
			chart.set(key, Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data))
		if ResourceLoader.exists(dest):
			var old := load(dest) as StreetSurvey
			if old.uv == chart.uv and old.roofs_png == chart.roofs_png and old.pavement_png == chart.pavement_png:
				print(prefix.get_file(), " lighting unchanged")
				quit()
				return
		quit(ResourceSaver.save(chart, dest, ResourceSaver.FLAG_COMPRESS))
		return
	out = FileAccess.open(work.path_join("geometry.bin"), FileAccess.WRITE)
	if not out:
		push_error("Unable to open lighting scratch")
		quit(1)
		return
	out.store_buffer(("HL02" if harbour else "GL02").to_ascii_buffer())
	out.store_32(size.x)
	out.store_32(size.y)
	out.store_float(origin.x)
	out.store_float(origin.y)
	out.store_float(pitch)
	var directions := PackedVector3Array()
	for hour: String in ["day", "dusk", "dawn"]:
		directions.append(TrackTheme.sun_direction(TrackTheme.with_conditions("city", hour, "")))
	out.store_buffer(directions.to_byte_array())
	# All tiles together form the single ground layer in GL02.
	var ground := load(prefix + "terrain.res") as MeshLibrary
	var tiles := ground.get_item_list()
	out.store_32(tiles.size())
	for index in tiles:
		_write_surface(ground.get_item_mesh(index), false)
	var layers := ["district", "landmarks"]
	if harbour:
		layers.append("structures")
	for layer: String in layers:
		var library := load(prefix + layer + ".res") as MeshLibrary
		var ids := library.get_item_list()
		out.store_32(ids.size())
		for id in ids:
			_write_surface(library.get_item_mesh(id))
	var boxes := PackedVector3Array()
	if not harbour:
		var track := Node3D.new()
		var paddock := GuiaScenery._paddock(track, TrackCatalog.build_path(TrackCatalog.MACAU))
		for parts in paddock.values():
			for t: Transform3D in parts:
				# Preserve slabs, balconies and roof shapes without turning
				# narrow railings or timing lines into whole opaque buildings.
				if minf(t.basis.x.length(), t.basis.z.length()) < 1.4:
					continue
				for x: float in [-0.5, 0.5]:
					for z: float in [-0.5, 0.5]:
						boxes.append(t * Vector3(x, 0.5, z))
		track.free()
		if boxes.is_empty():
			push_error("Missing pit roofs")
			quit(1)
			return
	out.store_32(boxes.size())
	out.store_buffer(boxes.to_byte_array())
	var grove := load(prefix + "woods.res") as TreeField
	out.store_32(grove.instance_count())
	for i in grove.instance_count():
		var xf := grove.transform_at(i)
		out.store_buffer(PackedVector3Array([xf.origin]).to_byte_array())
		out.store_float(xf.basis.y.length())
		out.store_buffer(PackedVector3Array([xf.basis.x,xf.basis.z]).to_byte_array())
	out.close()
	print(prefix.get_file(), " occluders ", boxes.size()/4, " pit slabs, ", grove.instance_count(), " trees, sun ", directions)
	quit()


func _write_surface(mesh: Mesh, count_surfaces := true) -> void:
	if count_surfaces:
		out.store_32(mesh.get_surface_count())
	else:
		assert(mesh.get_surface_count() == 1)
	for index in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(index)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var triangles: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
		out.store_32(vertices.size())
		out.store_32(triangles.size())
		out.store_32(colors.size())
		out.store_buffer(vertices.to_byte_array())
		out.store_buffer(triangles.to_byte_array())
		out.store_buffer(colors.to_byte_array())
