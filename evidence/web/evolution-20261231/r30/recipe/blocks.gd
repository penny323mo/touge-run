extends SceneTree
## Diagnostic ground-level photographs of the real packed district. The
## moving WebKit tests use the unmodified chase camera. This rig does not.
const SHOTS := {
	"fork":[Vector3(-618.,5.51,-295.82),Vector3(-654.,4.22,-295.48),54.],
	"mouth":[Vector3(-642.,6.26,-295.12),Vector3(-695.,4.2,-294.4),60.],
	"over":[Vector3(-693.,121.,-290.),Vector3(-693.,3.4,-290.1),52.],
	"radius":[Vector3(-659.,82.,-302.75),Vector3(-659.,3.74,-302.85),41.],
	"crosswalk":[Vector3(-652.2,5.41,-323.5),Vector3(-661.8,4.44,-294.72),66.],
	"verge":[Vector3(-638.4,6.83,-297.84),Vector3(-661.,5.1,-306.39),62.],
	"return":[Vector3(-698.75,5.52,-291.65),Vector3(-621.,5.61,-296.),53.],
	"end":[Vector3(-713.,5.65,-289.),Vector3(-757.,3.24,-288.),65.],
	"stop":[Vector3(-752.,5.55,-291.86),Vector3(-686.,3.68,-292.3),60.],
	"tower":[Vector3(-673.,8.81,-286.62),Vector3(-659.,5.32,-313.11),61.],
	"diverge":[Vector3(-632.,21.17,-288.),Vector3(-659.,3.65,-299.34),48.],
	"packs":[Vector3(-762.9,5.89,-291.62),Vector3(-770.,4.03,-289.34),60.],
	"bridge1":[Vector3(-110.06,5.44,-297.),Vector3(-157.37,8.06,-295.77),50.],
	"bridge2":[Vector3(-174.81,5.54,-297.02),Vector3(-226.,8.33,-295.82),52.],
	"cross":[Vector3(-212.58,5.38,-295.84),Vector3(-151.,6.73,-294.58),53.],
	"sign":[Vector3(-610.,5.28,-294.6),Vector3(-645.,9.51,-304.),61.],
}
func _initialize() -> void:
	var site := OS.get_environment("GUIA_PHOTO_DIR")
	if OS.get_environment("GUIA_TEST_PROFILE")!="isolated" or not site.is_absolute_path() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	call_deferred("shoot",site)
func shoot(site: String) -> void:
	GameConfig.track_id="TRK-15"
	GameConfig.reverse=false
	GameConfig.car_id="gt"
	GameConfig.time_of_day=OS.get_environment("GUIA_HOUR")
	GameConfig.weather="clear"
	GameConfig.set_mode_index(0)
	var main: Node3D=load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	while paused:
		await process_frame
	await process_frame
	paused=true
	main.process_mode=Node.PROCESS_MODE_DISABLED
	root.set_canvas_cull_mask_bit(0,false)
	for node in main.get_children():
		if node is CanvasLayer:
			node.visible=false
	var camera := Camera3D.new()
	camera.near=.13
	camera.far=900.
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	main.add_child(camera)
	camera.current=true
	root.msaa_3d=Viewport.MSAA_4X
	root.scaling_3d_scale=1.
	var choices := OS.get_cmdline_user_args()
	for key: String in SHOTS:
		if not choices.is_empty() and not key in choices:
			continue
		var shot: Array=SHOTS[key]
		camera.global_position=shot[0]
		camera.look_at(shot[1],Vector3.UP)
		camera.fov=shot[2]
		var roll:=float(shot[3]) if shot.size()==4 else 0.
		camera.rotate_object_local(Vector3.BACK,deg_to_rad(roll))
		for j in 5:
			await RenderingServer.frame_post_draw
		var result:=root.get_texture().get_image()
		var filename:=site.path_join(GameConfig.time_of_day+"-"+key+".png")
		if result==null or result.save_png(filename)!=OK:
			quit(1)
			return
		var eye: Vector3 = shot[0]
		var target: Vector3 = shot[1]
		var receipt := {
			"eye":[eye.x,eye.y,eye.z],"target":[target.x,target.y,target.z],
			"fov":camera.fov,"roll":roll,"hour":GameConfig.time_of_day,"track":GameConfig.track_id,
			"msaa":4 if root.msaa_3d==Viewport.MSAA_4X else -1,
			"scale":root.scaling_3d_scale,"weather":GameConfig.weather,
			"sha256":FileAccess.get_sha256(filename),
			"width":result.get_width(),"height":result.get_height(),
			"engine":Engine.get_version_info().string,
			"scene_commit":OS.get_environment("GUIA_PHOTO_COMMIT"),
			"scene_dirty":OS.get_environment("GUIA_PHOTO_DIRTY")!="0"}
		var metadata := FileAccess.open(filename.get_basename()+".json",FileAccess.WRITE)
		if metadata==null:
			quit(1)
			return
		metadata.store_line(JSON.stringify(receipt,"  "))
		metadata.close()
		print(key," ",result.get_size()," ",camera.global_position," fov ",camera.fov)
	paused=false
	main.queue_free()
	for i in 5:
		await process_frame
	quit()
