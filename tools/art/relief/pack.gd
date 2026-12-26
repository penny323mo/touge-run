extends SceneTree
## Fixed, signed elevation grade per direction and radial station. One
## compact table contains multiple valleys, no GeoTIFF decoder at runtime.
const ASSET := "res://game/assets/models/hinterland.res"


func _initialize() -> void:
	var data := FileAccess.get_file_as_bytes(OS.get_environment("RELIEF_INPUT"))
	const GRADES := 16 * 512 * 8 * 2
	const SIZE := 208
	if data.size() != GRADES + SIZE * SIZE * 2:
		quit(1)
		return
	var res := Resource.new()
	var elevations := data.slice(0, GRADES)
	var folds := data.slice(GRADES)
	res.set_meta("grades", elevations)
	res.set_meta("slope", folds)
	res.set_meta("tile", SIZE)
	if OS.get_environment("RELIEF_WRITE") == "1":
		if ResourceSaver.save(res, ASSET, ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
	var actual := ResourceLoader.load(ASSET, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not actual or actual.get_meta("grades") != elevations or actual.get_meta("slope") != folds or actual.get_meta("tile") != SIZE:
		quit(1)
		return
	print("PASS all elevation tables reloaded")
	quit()
