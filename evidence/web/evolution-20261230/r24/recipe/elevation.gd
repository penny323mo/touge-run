extends SceneTree
## Diagnostic ground-level photographs of the real packed district. The
## moving WebKit tests use the unmodified chase camera. This rig does not.
const SHOTS := {
	"wtc": [Vector3(40.,5.6,-300.),Vector3(38.4,21.,-277.1),95.],
	"wtc-east": [Vector3(97.,6.,-298.),Vector3(47.,26.,-266.),75.],
	"wtc-west": [Vector3(6.,6.,-293.),Vector3(52.,28.,-258.),72.],
	"court": [Vector3(-23.75,5.65,-304.6),Vector3(-23.75,8.2,-320.),80.],
	"dropoff": [Vector3(-8.,5.5,-317.7),Vector3(-26.,6.22,-317.7),73.],
	"across": [Vector3(26.,5.6,-292.8),Vector3(-14.,28.,-335.),86.],
	"entry": [Vector3(-13.,5.62,-309.8),Vector3(-25.,7.88,-319.),69.],
	"corner": [Vector3(13.,5.45,-309.46),Vector3(-33.,7.6,-312.),61.],
	"pj": [Vector3(-23.,6.,-295.),Vector3(-25.,9.,-314.),57.],
	"pj-wide": [Vector3(13.,6.,-293.),Vector3(-24.,29.,-330.),85.],
	"west": [Vector3(-481.,6.,-296.),Vector3(-409.,65.,-217.),84.],
	"star-street": [Vector3(-455.,5.,-295.),Vector3(-414.,30.,-257.),83.],
	"waldo-entry": [Vector3(232.,6.3,-343.),Vector3(205.,13.,-373.),68.],
	"star": [Vector3(-343.,6.,-292.),Vector3(-409.,65.,-217.),90.],
	"front": [Vector3(-408.,5.4,-283.),Vector3(-409.,43.,-247.),95.],
	"bridge": [Vector3(-336.,7.,-305.),Vector3(-411.,64.,-207.),76.],
	"ground": [Vector3(-352.,5.,-288.),Vector3(-415.,61.,-212.),82.],
	"angle": [Vector3(-296.,6.,-293.),Vector3(-409.,73.,-217.),75.],
	"low": [Vector3(-334.,6.9,-293.),Vector3(-407.,22.,-257.),55.],
	"apron": [Vector3(-367.,5.6,-293.),Vector3(-406.,14.,-262.),64.],
	"vista": [Vector3(-227.,11.,-298.),Vector3(-408.,67.,-224.),56.],
	"land": [Vector3(-231.,5.5,-290.),Vector3(-288.,30.,-339.),68.],
	"lisboa": [Vector3(-599.,6.,-290.),Vector3(-716.,33.,-357.),49.],
	"police": [Vector3(-12.,6.,-294.),Vector3(-24.,22.,-332.),82.],
	"waldo": [Vector3(243.,6.2,-352.),Vector3(209.,23.,-384.),78.],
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
			"fov":camera.fov,"hour":GameConfig.time_of_day,"track":GameConfig.track_id,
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
