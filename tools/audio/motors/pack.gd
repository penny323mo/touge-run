extends SceneTree
## Turn the C++ renderer's signed, little-endian PCM into native Godot resources.
## Resources live in the selected car's pack. Nothing is generated during play.

const OUTPUT := "res://game/assets/audio/motors/"


func _initialize() -> void:
	var dir := OS.get_environment("TOUGE_MOTOR_DIR")
	var check := OS.get_environment("TOUGE_CHECK_MOTORS") == "1"
	if dir.is_empty():
		push_error("Use tools/audio/motors/build.sh")
		quit(2)
		return
	for id: String in ["muscle", "hyper", "sedan", "coupe", "pod", "liner",
			"sprint", "roadster", "apex", "vector", "kart", "formula", "grandprix", "moto"]:
		var data := FileAccess.get_file_as_bytes(dir.path_join(id + ".s16"))
		var path := (OUTPUT if check else dir.path_join("scenes/")) + id + ".res"
		if not _verify_track(path, data, check):
			push_error("Bad or missing engine resource " + id)
			quit(1)
			return
		print(id, " verified ", data.size(), " bytes PCM")
	quit()


func _verify_track(path: String, data: PackedByteArray, check: bool) -> bool:
	if data.size() != 76800:
		return false
	if not check:
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = 24000
		wav.stereo = false
		wav.data = data
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = 38400
		if ResourceSaver.save(wav, path, ResourceSaver.FLAG_COMPRESS) != OK:
			return false
	if not FileAccess.file_exists(path) or FileAccess.get_file_as_bytes(path).size() > 96 * 1024:
		return false
	var copy := ResourceLoader.load(path, "AudioStreamWAV", ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamWAV
	if copy == null or copy.format != AudioStreamWAV.FORMAT_16_BITS or copy.stereo or copy.mix_rate != 24000 \
			or copy.loop_mode != AudioStreamWAV.LOOP_FORWARD or copy.loop_begin != 0 or copy.loop_end != 38400:
		return false
	# libm may round an individual sine very slightly differently across hosts.
	var current := copy.data
	if current.size() != data.size():
		return false
	for i in range(0, current.size(), 2):
		if absi(data.decode_s16(i) - current.decode_s16(i)) > 1:
			return false
	return true
