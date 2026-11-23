extends SceneTree
## Shop sign lettering as ready meshes (2026-11-23): building a TextMesh for the sixteen Chinese shop
## names took ~85 ms natively while a city course loaded (seconds on a phone). One ArrayMesh, surface
## k = TrackBuilder.SHOP_NAMES[k]. Re-run after changing SHOP_NAMES or the sign font size:
##   godot --headless --path . --script tools/bake_sign_meshes.gd
func _initialize() -> void:
	var font: Font = load("res://game/assets/fonts/ui_tc.ttf")
	var out := ArrayMesh.new()
	for nm: String in TrackBuilder.SHOP_NAMES:
		var tm := TrackBuilder.sign_text_mesh(nm, font)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tm.get_mesh_arrays())
		out.surface_set_name(out.get_surface_count() - 1, nm)
	var err := ResourceSaver.save(out, TrackBuilder.SIGN_MESHES, ResourceSaver.FLAG_COMPRESS)
	print("sign meshes: %d names -> %s (%s)" % [out.get_surface_count(), TrackBuilder.SIGN_MESHES, error_string(err)])
	quit(0 if err == OK else 1)
