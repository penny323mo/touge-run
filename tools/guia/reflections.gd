extends SceneTree
## Directional, world-aligned upper hemispheres from the two real mesh
## libraries. These probes follow the physical road before grid run-out.
const PREFIX := "res://game/assets/models/trk15_"
const TILES := Vector2i(48,32)
const SIDE := 48
const TEX := "res://game/assets/textures/acg/facade"
const SOURCES := ["002_color","003_color","006_color","002_emission","003_emission"]
var folder := OS.get_environment("GUIA_REFLECTION_DIR")


func _initialize() -> void:
	if not folder.is_absolute_path() or not FileAccess.file_exists(folder.path_join("reflections")):
		push_error("Compile reflections.cpp in GUIA_REFLECTION_DIR")
		quit(2)
		return
	if not _geometry():
		push_error("Incomplete Guia city data")
		quit(1)
		return
	var log := []
	var status := OS.execute(folder.path_join("reflections"),[folder,str(SIDE)],log,true)
	print("".join(log))
	if status != 0 or not _commit("--check" in OS.get_cmdline_user_args()):
		push_error("Guia reflection bake or geometry check failed")
		quit(1)
		return
	quit()


## The geometry in the game is kept in world coordinates. Keep the exact
## same transforms, including tilted faces and the actual local pit grade.
func _structures(path: TrackPath) -> Array[Array]:
	var cells: Array[Array] = []
	var cube := BoxMesh.new().get_mesh_arrays()
	var vertices: PackedVector3Array = cube[Mesh.ARRAY_VERTEX]
	var triangles: PackedInt32Array = cube[Mesh.ARRAY_INDEX]
	var stage := Node3D.new()
	stage.set_meta("guia_light",{})
	stage.set_meta("guia_night",false)
	GuiaScenery._furniture(stage,path,func(groups: Dictionary, _title: String) -> void:
		for paint: int in groups:
			var points := PackedVector3Array()
			var indices := PackedInt32Array()
			for frame: Transform3D in groups[paint]:
				var offset := points.size()
				points.append_array(frame * vertices)
				for idx in triangles:
					indices.append(offset+idx)
			var colours := PackedColorArray()
			colours.resize(points.size())
			colours.fill(Color(GuiaScenery.PAINT[paint]))
			cells.append([points,colours,indices])
	)
	var first := stage.get_child_count()
	GuiaScenery._road_support(stage,path)
	var count := 0
	for i in range(first,stage.get_child_count()):
		var face := stage.get_child(i) as MeshInstance3D
		var points: PackedVector3Array = face.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var indices := PackedInt32Array()
		# The runtime builds a triangle strip. Reverse every other face.
		for j in range(points.size()-2):
			indices.append(j+j%2)
			indices.append(j+1-j%2)
			indices.append(j+2)
		var colours := PackedColorArray()
		colours.resize(points.size())
		colours.fill(Color("686a64"))
		cells.append([points,colours,indices])
		count += 1
	stage.free()
	print(cells.size()," furniture batches including ",count," road supports")
	if count!=2 or cells.size()<20:
		cells.clear()
	return cells


func _cell(out: FileAccess,points: PackedVector3Array,colours: PackedColorArray,indices: PackedInt32Array,uv := PackedVector2Array()) -> bool:
	if uv.is_empty():
		uv.resize(points.size())
	if points.size()!=colours.size() or uv.size()!=points.size() or indices.is_empty():
		return false
	out.store_32(points.size())
	out.store_32(indices.size())
	out.store_buffer(points.to_byte_array())
	out.store_buffer(colours.to_byte_array())
	out.store_buffer(uv.to_byte_array())
	out.store_buffer(indices.to_byte_array())
	return true


func _geometry() -> bool:
	var out := FileAccess.open(folder.path_join("world.bin"),FileAccess.WRITE)
	if out == null:
		return false
	out.store_buffer("GR03".to_ascii_buffer())
	var path := TrackCatalog.build_path(TrackCatalog.MACAU)
	var centres := PackedVector3Array()
	for station in TILES.x*TILES.y:
		var at := float(station)*(path.count()-1)/(TILES.x*TILES.y)
		var k := floori(at)
		var p := path.positions[k].lerp(path.positions[k+1],at-k)
		centres.append(p+Vector3.UP*1.38)
	out.store_32(TILES.x)
	out.store_32(TILES.y)
	out.store_float(path.length)
	out.store_buffer(centres.to_byte_array())
	for group in ["district","landmarks","terrain"]:
		var cells := load(PREFIX+group+".res") as MeshLibrary
		if not cells:
			return false
		var ids := cells.get_item_list()
		out.store_32(ids.size())
		for id in ids:
			var mesh := cells.get_item_mesh(id)
			if not mesh or mesh.get_surface_count()!=1:
				return false
			var arrays := mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var uv := PackedVector2Array()
			if arrays[Mesh.ARRAY_TEX_UV] != null:
				uv = arrays[Mesh.ARRAY_TEX_UV]
			if group=="terrain":
				for k in colours.size():
					colours[k] = Color("6a655e").lerp(Color("28452e"),colours[k].a)
			if not _cell(out,points,colours,indices,uv):
				return false
	var structures := _structures(path)
	if structures.is_empty():
		return false
	out.store_32(structures.size())
	for parts in structures:
		if not _cell(out,parts[0],parts[1],parts[2]):
			return false
	var trees := load(PREFIX+"woods.res") as TreeField
	if not trees or trees.transforms.size()!=trees.instance_count()*12:
		return false
	out.store_32(trees.instance_count())
	out.store_buffer(trees.transforms.to_byte_array())
	# Average over small facade details. A window reflected on a rear
	# quarter panel usually covers a fraction of a pixel on a phone.
	for name in SOURCES:
		var source := Image.load_from_file(ProjectSettings.globalize_path(TEX+name+".jpg"))
		if source == null or source.is_empty():
			return false
		source.convert(Image.FORMAT_RGB8)
		source.resize(128,128,Image.INTERPOLATE_TRILINEAR)
		out.store_buffer(source.get_data())
	# Use rendered centre lines (the display snaps to a path sample).
	var aim := PackedVector3Array()
	for metres: float in [110.0,1690.0,4495.0,5930.0]:
		aim.append(path.transform_at(metres).origin+Vector3.UP*1.38)
	aim.append(path.transform_at(60.)*Vector3(-24.28,1.38,0.))
	aim.append(path.transform_at(0.)*Vector3(9.2,9.5,0.))
	out.store_buffer(aim.to_byte_array())
	out.close()
	return true


func _commit(check: bool) -> bool:
	var size := TILES*SIDE
	for key: String in ["facets","lit_facets","dusk_facets"]:
		var bytes := FileAccess.get_file_as_bytes(folder.path_join(key+".bin"))
		if bytes.size()!=size.x*size.y*4:
			return false
		var img := Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,bytes)
		var target := PREFIX+key+".res"
		var old := GuiaScenery.reflection_image(target)
		var same := old!=null and old.get_data()==bytes
		print(key," ",size," exact match ",same)
		if same:
			continue
		if check:
			return false
		var sheet := Resource.new()
		var encoded := img.save_webp_to_buffer(false,1.0)
		var decoded := Image.new()
		if decoded.load_webp_from_buffer(encoded)!=OK or decoded.get_data()!=bytes:
			return false
		sheet.set_meta("dome_webp",encoded)
		if ResourceSaver.save(sheet,target)!=OK:
			return false
	return true
