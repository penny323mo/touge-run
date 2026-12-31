extends SceneTree
## Diagnostic ground-level photographs of the real packed district. The
## moving WebKit tests use the unmodified chase camera. This rig does not.
const SHOTS := {
	"sweep":[Vector3(-606.1,5.11,-294.62),Vector3(-641.4,7.89,-297.),58.],
	"work":[Vector3(-618.55,5.36,-292.27),Vector3(-630.,6.55,-305.81),58.],
	"ramp":[Vector3(-642.,5.65,-292.59),Vector3(-627.,6.34,-305.92),63.],
	"tv":[Vector3(-641.5,8.60,-284.64),Vector3(-625.54,8.38,-303.8),64.],
	"stand":[Vector3(-629.,5.51,-300.25),Vector3(-597.,7.49,-285.),54.],
	"pole":[Vector3(-566.99,5.33,-298.75),Vector3(-589.,8.20,-285.01),53.],
	"overview":[Vector3(-641.6,75.,-309.22),Vector3(-641.6,3.64,-309.28),45.],
	"lines":[Vector3(-637.76,14.68,-291.67),Vector3(-648.46,3.65,-304.34),53.],
	"exit":[Vector3(-647.,6.4,-298.83),Vector3(-652.9,3.76,-316.05),48.],
	"hammer":[Vector3(-654.4,6.65,-326.6),Vector3(-644.6,5.29,-299.51),54.],
	"door":[Vector3(-633.42,5.82,-291.30),Vector3(-626.31,11.2,-312.04),56.],
	"roof":[Vector3(-629.,15.2,-291.19),Vector3(-628.,19.,-308.),67.],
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
