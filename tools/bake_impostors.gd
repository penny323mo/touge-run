extends SceneTree
## Renders CC0 scanned tree models (../_toolchain/assets_src/models/*) into impostor card atlases.
## Needs a real GPU: run WITHOUT --headless:  godot --path . --script tools/bake_impostors.gd
## Output per tree: game/assets/textures/ph/imp_<name>.png  (2 views side by side: azimuth 0° | 90°)
##                  game/assets/textures/ph/imp_<name>.json (metres: card size, centre height)

const VIEW := 1024
const SRC := "../_toolchain/assets_src/models/"
const TREES: Array[String] = ["jacaranda_tree", "island_tree_02"]


func _initialize() -> void:
	_run()


func _run() -> void:
	for name: String in TREES:
		await _bake(name)
	quit()


func _bake(name: String) -> void:
	var abs_path := ProjectSettings.globalize_path("res://").path_join(SRC).path_join(name).path_join(name + ".gltf").simplify_path()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(abs_path, state)
	if err != OK:
		push_error("cannot load %s (%d)" % [abs_path, err])
		return
	var model := doc.generate_scene(state) as Node3D

	var vp := SubViewport.new()
	vp.size = Vector2i(VIEW, VIEW)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(model)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.86, 1.0)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.88)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	await process_frame

	var aabb := _aabb(model)
	var centre := aabb.get_center()
	var horiz := maxf(aabb.size.x, aabb.size.z)
	var card := maxf(aabb.size.y, horiz) * 1.03
	cam.size = card
	cam.near = 0.05
	cam.far = card * 4.0
	var atlas := Image.create(VIEW * 2, VIEW, false, Image.FORMAT_RGBA8)
	for v in 2:
		var az := v * PI * 0.5
		var dir := Vector3(sin(az), 0, cos(az))
		cam.global_position = centre + dir * card * 1.5
		cam.look_at(centre, Vector3.UP)
		# light from the upper front-left of each view so both cards read as sunlit
		sun.global_transform = Transform3D(Basis.looking_at((-dir - Vector3.UP * 1.1 + dir.cross(Vector3.UP) * 0.6).normalized(), Vector3.UP), Vector3.ZERO)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(img, Rect2i(0, 0, VIEW, VIEW), Vector2i(v * VIEW, 0))
	var cover := _clean_alpha(atlas)
	var out := "res://game/assets/textures/ph/imp_%s" % name
	atlas.save_png(out + ".png")
	var meta := {"card_m": card, "centre_y_m": centre.y - aabb.position.y, "height_m": aabb.size.y, "width_m": horiz, "coverage": cover,
		"source": "https://polyhaven.com/a/" + name, "license": "CC0 1.0"}
	FileAccess.open(out + ".json", FileAccess.WRITE).store_string(JSON.stringify(meta, "  "))
	print("impostor ", name, " ", JSON.stringify(meta))
	vp.queue_free()
	await process_frame


func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var a := m.global_transform * m.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out


## Hard-edge the alpha and flood leaf colour into transparent texels (prevents dark fringes in mipmaps).
func _clean_alpha(img: Image) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var sum := Color(0, 0, 0, 0)
	var n := 0
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				sum += Color(c.r, c.g, c.b, 0)
				n += 1
	var avg := Color(sum.r / maxi(n, 1), sum.g / maxi(n, 1), sum.b / maxi(n, 1), 0.0)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a < 0.35:
				img.set_pixel(x, y, avg)
			else:
				# un-premultiply edge texels and keep them opaque enough for alpha-scissor
				var a := maxf(c.a, 0.001)
				img.set_pixel(x, y, Color(minf(c.r / a, 1.0), minf(c.g / a, 1.0), minf(c.b / a, 1.0), c.a))
	return float(n) / float(w * h)
