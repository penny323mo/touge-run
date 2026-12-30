extends SceneTree
## Offline lighting for the lower storeys and covered streets. The C++
## baker uses world metres. Only secondary UVs and a filtered RGBA texture
## go into the course pack. Never write anything if validation fails.
const PREFIX := "res://game/assets/models/trk15_"
const DIM := 1536
var directory := OS.get_environment("GUIA_LIGHT_DIR")


func _initialize() -> void:
	if not directory.is_absolute_path() or not FileAccess.file_exists(directory.path_join("arcades")):
		push_error("Set GUIA_LIGHT_DIR and compile arcades.cpp first")
		quit(2)
		return
	var district := load(PREFIX+"district.res") as MeshLibrary
	if not _export_geometry(district):
		quit(1)
		return
	var lines := []
	var result := OS.execute(directory.path_join("arcades"),[directory,str(DIM)],lines,true)
	print("".join(lines))
	if result != 0 or not _finish(district, "--check" in OS.get_cmdline_user_args()):
		push_error("Arcade light atlas failed its geometry or data check")
		quit(1)
		return
	quit()


func _export_geometry(district: MeshLibrary) -> bool:
	var stream := FileAccess.open(directory.path_join("plates.bin"),FileAccess.WRITE)
	if not stream:
		return false
	stream.store_buffer("AG01".to_ascii_buffer())
	var path := TrackCatalog.build_path(TrackCatalog.MACAU)
	var samples := PackedVector3Array()
	for k in range(0,path.count(),3):
		samples.append(path.positions[k])
	stream.store_32(samples.size())
	stream.store_buffer(samples.to_byte_array())
	for hour: String in ["day","dusk","dawn"]:
		var direction := TrackTheme.sun_direction(TrackTheme.with_conditions("city",hour,""))
		stream.store_buffer(PackedVector3Array([direction]).to_byte_array())
	var ids := district.get_item_list()
	stream.store_32(ids.size())
	for id in ids:
		var mesh := district.get_item_mesh(id)
		if mesh.get_surface_count()!=1:
			return false
		var a := mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var colours: PackedColorArray = a[Mesh.ARRAY_COLOR]
		if normals.size()!=vertices.size() or colours.size()!=vertices.size():
			return false
		stream.store_32(vertices.size())
		stream.store_32(indices.size())
		stream.store_buffer(vertices.to_byte_array())
		stream.store_buffer(normals.to_byte_array())
		stream.store_buffer(colours.to_byte_array())
		stream.store_buffer(indices.to_byte_array())
	stream.close()
	return true


func _finish(district: MeshLibrary,check_only: bool) -> bool:
	var stream := FileAccess.open(directory.path_join("panels.bin"),FileAccess.READ)
	if not stream or stream.get_32()!=DIM or stream.get_32()!=district.get_item_list().size():
		return false
	var pixels := stream.get_buffer(DIM*DIM*4)
	if pixels.size()!=DIM*DIM*4:
		return false
	var atlas := Image.create_from_data(DIM,DIM,false,Image.FORMAT_RGBA8,pixels)
	var changed := 0
	for id in district.get_item_list():
		var count := stream.get_32()
		var mesh := district.get_item_mesh(id)
		var data := mesh.surface_get_arrays(0)
		var uv: PackedVector2Array
		if count>0:
			if count!=data[Mesh.ARRAY_VERTEX].size():
				return false
			uv=stream.get_buffer(count*8).to_vector2_array()
			if uv.size()!=count:
				return false
			for p in uv:
				if not p.is_finite() or p.x<0. or p.y<0. or p.x>1. or p.y>1.:
					return false
		var existing: PackedVector2Array
		if data[Mesh.ARRAY_TEX_UV2]!=null:
			existing=data[Mesh.ARRAY_TEX_UV2]
		if uv==existing:
			continue
		changed+=1
		if not check_only:
			data[Mesh.ARRAY_TEX_UV2]=uv if count else null
			var replacement := ArrayMesh.new()
			replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			# A second encode of Godot's octahedral normals moves their
			# least significant bits and can change chart orientation.
			# Preserve the entire original position/normal/tangent stream.
			# UV2 lives in the independent attribute stream.
			var original: Dictionary = mesh.get("_surfaces")[0]
			var surfaces: Array = replacement.get("_surfaces")
			if (surfaces.size()!=1 or surfaces[0].vertex_count!=original.vertex_count
					or surfaces[0].vertex_data.size()!=original.vertex_data.size()
					or (surfaces[0].format ^ original.format)!=(1 << Mesh.ARRAY_TEX_UV2)
					and surfaces[0].format!=original.format):
				return false
			surfaces[0].vertex_data=original.vertex_data
			var patched := ArrayMesh.new()
			patched.set("_surfaces",surfaces)
			if patched.get_surface_count()!=1:
				return false
			var check := patched.surface_get_arrays(0)
			for slot in data.size():
				if check[slot]!=data[slot]:
					return false
			district.set_item_mesh(id,patched)
	if stream.get_position()!=stream.get_length():
		return false
	stream.close()
	var target := PREFIX+"arcades.res"
	var same := false
	if ResourceLoader.exists(target):
		var old := load(target) as Image
		same=old!=null and old.get_size()==atlas.get_size() and old.get_data()==pixels
	print("Arcade light, changed cells ",changed,", atlas match ",same)
	if check_only:
		return changed==0 and same
	if not same and ResourceSaver.save(atlas,target,ResourceSaver.FLAG_COMPRESS)!=OK:
		return false
	return changed==0 or ResourceSaver.save(district,PREFIX+"district.res",ResourceSaver.FLAG_COMPRESS)==OK
