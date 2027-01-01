extends SceneTree
## Dump the actual Godot triangle positions and material IDs, after each
## import and mesh encoding step. No project or player files are written.
const RES := "res://game/assets/models/trk16_terrain.res"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path() or FileAccess.file_exists(args[0]):
		quit(2)
		return
	var mesh_library := ResourceLoader.load(RES, "", ResourceLoader.CACHE_MODE_IGNORE) as MeshLibrary
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if not mesh_library or not file:
		quit(3)
		return
	var cells := mesh_library.get_item_list()
	file.store_buffer("SR01".to_ascii_buffer())
	file.store_32(cells.size())
	var faces := 0
	for id in cells:
		var mesh := mesh_library.get_item_mesh(id)
		if mesh.get_surface_count() != 1 or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
			quit(4)
			return
		var a := mesh.surface_get_arrays(0)
		var xyz: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var rgba: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if xyz.size() != rgba.size() or indices.size() % 3 != 0 or indices.is_empty():
			quit(5)
			return
		var codes := PackedByteArray()
		for color in rgba:
			codes.append(roundi(color.a * 255.))
		file.store_32(xyz.size())
		file.store_32(indices.size())
		file.store_buffer(xyz.to_byte_array())
		file.store_buffer(indices.to_byte_array())
		file.store_buffer(codes)
		faces += indices.size() / 3
	file.close()
	print("Terrain ", FileAccess.get_sha256(RES), " cells ", cells.size(), " faces ", faces)
	quit()
