extends SceneTree
## Bake scalar occlusion and tangent slopes, never a sunlit photograph.
## The source maps and their license are listed in licenses/LICENSE_LEDGER.md.
const MAPS := {
	"diff": "c6be671d52946f04a270ba721b0dc5b00a3cd0ad88bd812c205fadcf642b1a75",
	"nor_gl": "11bff093f11f837fdb7667a40098d7b9ace0413cd480114c1063c5c48cb6fd47",
	"arm": "2e1d9e433ced812c6a8331a0b1a26ff0d05edd96d492337759911a9d2a0f7338",
}
const PREFIX := "res://game/assets/models/trk17_"
const CUT_PIXELS := 640


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0].is_absolute_path() or not args[1].is_absolute_path():
		push_error("Supply the absolute path to the source folder and crown RGB")
		quit(2)
		return
	var stone := _relief(args[0])
	var crowns := FileAccess.get_file_as_bytes(args[1])
	if stone == null or crowns.size() != 512*512*3:
		push_error("Incomplete or altered relief input")
		quit(1)
		return
	var forest := Image.create_from_data(512,512,false,Image.FORMAT_RGB8,crowns)
	if not _save("granite",stone) or not _save("canopy",forest) or not _save("cover",_coverage()):
		push_error("Failed to write and read back the mountain relief")
		quit(1)
		return
	quit()


func _save(key: String, data: Image) -> bool:
	if data == null:
		return false
	var path := PREFIX + key + ".res"
	if ResourceSaver.save(data,path,ResourceSaver.FLAG_COMPRESS) != OK:
		return false
	var check := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Image
	if check == null or check.get_data() != data.get_data() or check.get_size() != data.get_size():
		return false
	print("Packed ",key," ",data.get_size()," ",data.get_format())
	return true


func _relief(folder: String) -> Image:
	var bands := {}
	for key: String in MAPS:
		var file := folder.path_join("rock_face_04_%s_1k.jpg"%key)
		if FileAccess.get_sha256(file) != MAPS[key]:
			return null
		var channel := Image.new()
		if channel.load_jpg_from_buffer(FileAccess.get_file_as_bytes(file)) != OK:
			return null
		channel.resize(CUT_PIXELS,CUT_PIXELS,Image.INTERPOLATE_LANCZOS)
		bands[key] = channel
	var diffuse: Image = bands.diff
	var normal: Image = bands.nor_gl
	var material: Image = bands.arm
	var out := Image.create(CUT_PIXELS,CUT_PIXELS,false,Image.FORMAT_RGB8)
	for y in CUT_PIXELS:
		for x in CUT_PIXELS:
			var n := normal.get_pixel(x,y)
			var stone := diffuse.get_pixel(x,y).get_luminance()
			var cavity := material.get_pixel(x,y).r
			out.set_pixel(x,y,Color(n.r,n.g,clampf(stone*(.76+.91*cavity),.025,.97)))
	return out


func _coverage() -> Image:
	# Use the transforms that will ship. Open sky on a switchback stays
	# in world space no matter which direction the driver faces.
	var field := load(PREFIX+"woods.res") as TreeField
	var bounds := field.mesh.get_aabb()
	var width := maxf(bounds.size.x,bounds.size.z)
	var origin := Vector2(-2030,-6280)
	var pitch := 2.5
	var size := 2560
	var out := Image.create(size,size,false,Image.FORMAT_R8)
	out.set_meta("projection",Vector3(origin.x,origin.y,1./(pitch*size)))
	for i in field.instance_count():
		var pose := field.transform_at(i)
		var center := (Vector2(pose.origin.x,pose.origin.z)-origin)/pitch-Vector2(.5,.5)
		var radius := .49*width*pose.basis.x.length()/pitch
		var span := ceili(radius+.65)
		var cell := Vector2i(center.round())
		if cell.x<span or cell.y<span or cell.x+span>=size or cell.y+span>=size:
			push_error("Tree outside reflectance field")
			return null
		for y in range(cell.y-span,cell.y+span+1):
			for x in range(cell.x-span,cell.x+span+1):
				var d := Vector2(x,y).distance_to(center)
				var cover := 1.-smoothstep(.25*radius,radius+.62,d)
				var previous := out.get_pixel(x,y).r
				out.set_pixel(x,y,Color(previous+(1.-previous)*cover*.96,0.,0.))
	return out
