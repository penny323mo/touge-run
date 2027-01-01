extends SceneTree
## Bake with tools/guia/light_field.cpp. Read the shipped geometry so both
## directions, modelled podiums and the surveyed pit buildings share one skyline.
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
		if harbour:
			chart.frontage_rgba = FileAccess.get_file_as_bytes(work.path_join("harbour.rgba"))
			if chart.frontage_rgba.size() != size.x * size.y:
				push_error("Missing or truncated harbour shopfront lighting")
				quit(1)
				return
			chart.walkway_lamps = _walkway_lamps()
			if chart.walkway_lamps.is_empty():
				push_error("Missing or malformed harbour lamp lenses")
				quit(1)
				return
		if ResourceLoader.exists(dest):
			var old := load(dest) as StreetSurvey
			if (old.uv == chart.uv and old.roofs_png == chart.roofs_png
					and old.pavement_png == chart.pavement_png and old.walkway_lamps == chart.walkway_lamps
					and old.frontage_rgba == chart.frontage_rgba):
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
	out.store_buffer(("HL02" if harbour else "GL03").to_ascii_buffer())
	out.store_32(size.x)
	out.store_32(size.y)
	out.store_float(origin.x)
	out.store_float(origin.y)
	out.store_float(pitch)
	var directions := PackedVector3Array()
	for hour: String in ["day", "dusk", "dawn"]:
		directions.append(TrackTheme.sun_direction(TrackTheme.with_conditions("city", hour, "")))
	out.store_buffer(directions.to_byte_array())
	# All tiles together form the single ground layer in GL03.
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
		if not harbour and layer == "district" and not preload("res://tools/guia/grid_inventory.gd").present(library):
			quit(1)
			return
		var ids := library.get_item_list()
		out.store_32(ids.size())
		for id in ids:
			_write_surface(library.get_item_mesh(id))
	# HL02 keeps its unused box count. GL03 puts all roofs in the district.
	if harbour:
		out.store_32(0)
	var grove := load(prefix + "woods.res") as TreeField
	out.store_32(grove.instance_count())
	for i in grove.instance_count():
		var xf := grove.transform_at(i)
		out.store_buffer(PackedVector3Array([xf.origin]).to_byte_array())
		out.store_float(xf.basis.y.length())
		out.store_buffer(PackedVector3Array([xf.basis.x,xf.basis.z]).to_byte_array())
	out.close()
	print(prefix.get_file(), " skyline including street geometry, ", grove.instance_count(), " trees, sun ", directions)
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


## furniture.harbour_edge gives only the walkway lens material 5 in the
## street layer. A lens can straddle a cell. Recover its bounds across the
## entire library so seams and repeated vertices do not create extra lamps.
func _walkway_lamps() -> PackedVector3Array:
	var library := load(prefix + "street.res") as MeshLibrary
	var lenses: Array[AABB] = []
	var corners: Array[Dictionary] = []
	var counts := PackedInt32Array()
	for id in library.get_item_list():
		var arrays := library.get_item_mesh(id).surface_get_arrays(0)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in indices:
			if colours[i].a8 != 5:
				continue
			var point := positions[i]
			var index := -1
			for j in lenses.size():
				if lenses[j].get_center().distance_squared_to(point) < 1.0:
					lenses[j] = lenses[j].expand(point)
					index = j
					break
			if index < 0:
				index = lenses.size()
				lenses.append(AABB(point, Vector3.ZERO))
				corners.append({})
				counts.append(0)
			# Cell boundaries may duplicate a vertex. Count each face
			# corner once, retaining all 36 references per lens.
			corners[index][[point,normals[i]]] = true
			counts[index] += 1
	var heads := PackedVector3Array()
	if lenses.size() != 21:
		return heads
	for i in lenses.size():
		var lens := lenses[i]
		if counts[i] != 36 or corners[i].size() != 24 or lens.size.distance_to(Vector3(.53, .26, .53)) > .001:
			return PackedVector3Array()
		heads.append(lens.get_center())
	print("Promenade luminaires ", heads.size())
	return heads
