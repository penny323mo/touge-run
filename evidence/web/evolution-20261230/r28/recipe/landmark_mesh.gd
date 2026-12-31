extends SceneTree
## Read the actual packed hotel. Store numeric buffers in the isolated research
## directory for local inspection, without serialising any other model.
func _initialize() -> void:
	var dest := OS.get_environment("GUIA_SURVEY")
	if OS.get_environment("GUIA_TEST_PROFILE") != "isolated" or not dest.is_absolute_path() or not DirAccess.dir_exists_absolute(dest):
		quit(2)
		return
	var src := "res://game/assets/models/trk15_landmarks.res"
	var library := load(src) as MeshLibrary
	for id in library.get_item_list():
		if library.get_item_name(id) != "president-hotel":
			continue
		var mesh := library.get_item_mesh(id)
		if mesh.get_surface_count() != 1:
			quit(3)
			return
		var arrays := mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var main_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
		var light_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2] if arrays[Mesh.ARRAY_TEX_UV2]!=null else PackedVector2Array()
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if vs.size()!=normals.size() or vs.size()!=colors.size() or index.is_empty():
			quit(4)
			return
		print("HOTEL ",FileAccess.get_sha256(src)," ",vs.size()," vertices ",index.size()," indices ",mesh.get_aabb())
		for item in [["uv",main_uv.to_byte_array()],["uv2",light_uv.to_byte_array()],["p",vs.to_byte_array()],["n",normals.to_byte_array()],["c",colors.to_byte_array()],["i",index.to_byte_array()]]:
			var file := FileAccess.open(dest.path_join(item[0]+".bin"),FileAccess.WRITE)
			if not file or (not item[1].is_empty() and not file.store_buffer(item[1])):
				quit(5)
				return
			file.close()
		quit()
		return
	quit(1)
