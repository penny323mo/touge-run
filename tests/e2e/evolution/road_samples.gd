extends SceneTree
## Export the course guide for an external input driver. No runtime state,
## player files or camera changes are needed in the Web build.
func _initialize() -> void:
	var roads := {}
	for track: Dictionary in TrackCatalog.all():
		for rev: bool in [false, true]:
			var path := TrackCatalog.build_path(track, rev)
			var points := []
			for i in path.count():
				var pos := path.positions[i]
				points.append([pos.x, pos.z, path.headings[i], path.curvature[i]])
			roads[TrackCatalog.run_key(track, rev)] = points
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out.is_empty():
		quit(1)
		return
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string(JSON.stringify(roads))
	file.close()
	quit(0)
