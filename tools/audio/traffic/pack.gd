extends SceneTree
## Rebuild or compare the two mono effects without touching the user's settings.

func _initialize() -> void:
	var batch := OS.get_environment("TOUGE_PASSAGE_DIR")
	if batch.is_empty():
		push_error("Use tools/audio/traffic/build.sh")
		quit(2)
		return
	for id: String in ["wake", "clear"]:
		var pcm := FileAccess.get_file_as_bytes(batch.path_join(id + ".s16"))
		var loop := id == "wake"
		var samples := 28800 if loop else 7680
		if pcm.size() != samples * 2:
			quit(1)
			return
		var path := "res://game/assets/audio/traffic/" + id + ".res"
		var mode := AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		if OS.get_environment("TOUGE_WRITE_PASSAGE") == "1":
			var wav := AudioStreamWAV.new()
			wav.format = AudioStreamWAV.FORMAT_16_BITS
			wav.mix_rate = 24000
			wav.stereo = false
			wav.data = pcm
			wav.loop_end = samples
			wav.loop_mode = mode
			path = batch.path_join(id + ".res")
			if ResourceSaver.save(wav, path, ResourceSaver.FLAG_COMPRESS) != OK:
				quit(1)
				return
		var check := ResourceLoader.load(path, "AudioStreamWAV", ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamWAV
		if check == null or check.stereo or check.mix_rate != 24000 or check.loop_begin != 0 or check.loop_end != samples \
				or check.loop_mode != mode or check.format != AudioStreamWAV.FORMAT_16_BITS or check.data.size() != pcm.size():
			quit(1)
			return
		var data := check.data
		for index in range(0, data.size(), 2):
			if absi(data.decode_s16(index) - pcm.decode_s16(index)) > 1:
				quit(1)
				return
		print("Verified ", id, " samples ", samples, " loop ", loop)
	quit()
