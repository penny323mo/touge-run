extends SceneTree
## Package the four facade coefficients and the three reflection layers
## as data, without sRGB conversion, transparency cleanup or lossy imports.
const PREFIX := "res://game/assets/models/trk17_"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_absolute_path() or not args[1].is_absolute_path():
		push_error("Supply the two absolute optical field paths")
		quit(2)
		return
	var frames := FileAccess.get_file_as_bytes(args[0])
	var edges := FileAccess.get_file_as_bytes(args[1])
	if frames.size()!=512*256*4 or edges.size()!=768*288*4:
		push_error("Incomplete optical fields")
		quit(1)
		return
	if not store("frontage",Image.create_from_data(512,256,false,Image.FORMAT_RGBA8,frames)) or not store("skyline",Image.create_from_data(768,288,false,Image.FORMAT_RGBA8,edges)):
		push_error("Could not round-trip Twisk optical fields")
		quit(1)
		return
	quit()


func store(key: String, data: Image) -> bool:
	# The probe samples level zero. Store the facade mip chain offline so
	# neither a repeat startup nor a warm-up frame needs to construct it.
	if key=="frontage" and data.generate_mipmaps()!=OK:
		return false
	var path := PREFIX+key+".res"
	if ResourceSaver.save(data,path,ResourceSaver.FLAG_COMPRESS)!=OK:
		return false
	var copy := ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE) as Image
	if copy==null or copy.get_data()!=data.get_data() or copy.get_size()!=data.get_size() or copy.get_format()!=data.get_format():
		return false
	print("TWISK FIELD ",key," ",copy.get_size()," ",copy.get_format()," mipmaps ",copy.get_mipmap_count())
	return true
