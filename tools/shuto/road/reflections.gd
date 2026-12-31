extends SceneTree
## Offline hemispherical probes for the actual world-space MeshLibrary cells.
## Keep the same 2304×1536 GPU footprint as Guia. C1 is longer, so use 32²
## filtered tiles at 4.01 m intervals rather than 48² at 3.97 m.
const PREFIX := "res://game/assets/models/trk18_"
const TILES := Vector2i(72,48)
const SIDE := 32
const GROUPS := ["district","landmarks","skyline","terrain","deck","bores"]
var folder := OS.get_environment("SHUTO_REFLECTION_DIR")


func _initialize() -> void:
	if not folder.is_absolute_path() or not FileAccess.file_exists(folder.path_join("reflect")):
		push_error("Compile reflections.cpp in SHUTO_REFLECTION_DIR")
		quit(2)
		return
	if not _geometry():
		push_error("C1 reflection bake needs all six structures and the tree field")
		quit(1)
		return
	var log := []
	var solar := "--solar" in OS.get_cmdline_user_args()
	var args := PackedStringArray([folder,str(SIDE)])
	if solar:
		args.append("--solar")
	var result := OS.execute(folder.path_join("reflect"),args,log,true)
	print("".join(log))
	if result or not _save("--check" in OS.get_cmdline_user_args(),solar):
		push_error("C1 reflections or consistency check failed")
		quit(1)
		return
	quit()


func _geometry() -> bool:
	var out := FileAccess.open(folder.path_join("c1.bin"),FileAccess.WRITE)
	if not out:
		return false
	var path := TrackCatalog.build_path(TrackCatalog.SHUTO)
	var centres := PackedVector3Array()
	for i in TILES.x*TILES.y:
		var x := float(i)*(path.count()-1)/(TILES.x*TILES.y)
		var k := floori(x)
		centres.append(path.positions[k].lerp(path.positions[k+1],x-k)+Vector3.UP*1.38)
	out.store_32(TILES.x)
	out.store_32(TILES.y)
	out.store_float(path.length)
	for time: String in ["day","dusk","dawn"]:
		var sun := TrackTheme.sun_direction(TrackTheme.with_conditions("city",time,""))
		out.store_buffer(PackedVector3Array([sun]).to_byte_array())
	out.store_buffer(centres.to_byte_array())
	for key: String in GROUPS:
		var cells := load(PREFIX+key+".res") as MeshLibrary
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
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			if colours.size()!=points.size() or uv.size()!=points.size() or indices.is_empty():
				return false
			out.store_32(points.size())
			out.store_32(indices.size())
			out.store_buffer(points.to_byte_array())
			out.store_buffer(colours.to_byte_array())
			out.store_buffer(uv.to_byte_array())
			out.store_buffer(indices.to_byte_array())
	var trees := load(PREFIX+"woods.res") as TreeField
	if not trees or trees.transforms.size()!=trees.instance_count()*12:
		return false
	out.store_32(trees.instance_count())
	out.store_buffer(trees.transforms.to_byte_array())
	out.close()
	return true


func _save(check: bool, solar: bool) -> bool:
	var size := Vector2i(1856,1984) if solar else TILES*SIDE
	var layers := ["solar"] if solar else ["facets", "dusk_facets", "dawn_facets", "lit_facets"]
	for key: String in layers:
		var data := FileAccess.get_file_as_bytes(folder.path_join(key+".bin"))
		if data.size()!=size.x*size.y*4:
			return false
		var filename := PREFIX+key+".res"
		var prior := TrackBuilder.Shuto.solar_image(filename) if solar else GuiaScenery.reflection_image(filename)
		var same := prior!=null and prior.get_data()==data
		print("C1 ",key," ",size," identical ",same)
		if same:
			continue
		if check:
			return false
		var image := Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,data)
		var encoded := image.save_png_to_buffer() if solar else image.save_webp_to_buffer(false,1.)
		var decoded := Image.new()
		var status := decoded.load_png_from_buffer(encoded) if solar else decoded.load_webp_from_buffer(encoded)
		if status!=OK or decoded.get_data()!=data:
			return false
		var res := Resource.new()
		res.set_meta("solar_png" if solar else "dome_webp",encoded)
		if ResourceSaver.save(res,filename)!=OK:
			return false
	return true
