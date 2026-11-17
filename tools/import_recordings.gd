extends SceneTree
## Packs the loops made by tools/audio/prep_recordings.py into AudioStreamWAV resources (looping).
## REC_DIR=../_toolchain/assets_src/audio_out godot --headless --path . --script tools/import_recordings.gd
const OUT := "res://game/assets/audio/"


func _initialize() -> void:
	var src := OS.get_environment("REC_DIR")
	var ok := true
	for name: String in ["engine_low", "engine_mid", "skid_rec"]:
		var w := AudioStreamWAV.load_from_file(src.path_join(name + ".wav"))
		if w == null:
			push_error("cannot read " + name)
			ok = false
			continue
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = w.data.size() / 2
		var e := ResourceSaver.save(w, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
		print("audio ", name, " ", w.data.size() / 2, " samples @", w.mix_rate, " save=", e)
		ok = ok and e == OK
	quit(0 if ok else 1)
