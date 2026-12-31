extends SceneTree
## Diagnostic ground-level photographs of the real packed district. The
## moving WebKit tests use the unmodified chase camera. This rig does not.
const SHOTS := {
	"lake":[Vector3(-700.14,5.2,-270.35),Vector3(-745.25,21.,-209.49),58.],
	"subway":[Vector3(-560.,5.9,-291.),Vector3(-544.,3.7,-285.),66.],
	"loop":[Vector3(-569.,12.,-294.),Vector3(-526.,4.,-275.),60.],
	"curve":[Vector3(-700.,5.1,-257.),Vector3(-658.,40.,-129.),62.],
	"fortune":[Vector3(-537.,6.5,-343.),Vector3(-555.,33.,-356.),80.],
	"pavilion":[Vector3(-653.65,5.12,-275.76),Vector3(-535.,9.,-265.),63.],
	"return":[Vector3(-546.11,5.12,-271.22),Vector3(-619.,7.,-270.),61.],
	"westend":[Vector3(-716.,5.5,-256.),Vector3(-742.,7.3,-262.),61.],
	"round":[Vector3(-477.6,5.08,-236.42),Vector3(-501.,13.,-201.),66.],
	"kidney":[Vector3(-444.,5.63,-291.),Vector3(-551.,9.2,-253.),57.],
	"wynn":[Vector3(-442.,5.68,-284.),Vector3(-641.,23.,-186.),54.],
	"chicane":[Vector3(-626.,5.56,-293.),Vector3(-680.,8.,-289.),56.],
	"reverse":[Vector3(-652.,5.95,-294.),Vector3(-546.,12.,-294.),48.],
	"script":[Vector3(-552.,6.5,-277.),Vector3(-507.,42.,-316.),65.],
	"layout":[Vector3(-567.,105.,-309.),Vector3(-565.,3.,-257.),65.],
	"kam":[Vector3(-519.,6.5,-287.),Vector3(-548.,32.,-316.),77.],
	"upper":[Vector3(-454.,5.7,-289.),Vector3(-492.,51.,-314.),74.],
	"exit":[Vector3(-505.,5.58,-284.1),Vector3(-553.,15.,-306.),61.],
	"grid":[Vector3(-482.,5.18,-265.),Vector3(-541.,34.,-322.),66.],
	"wide":[Vector3(-442.863,4.131,-239.116),Vector3(-461.269,20.450,-325.689),79.197,.509],
	"plaza":[Vector3(-442.737,4.160,-240.),Vector3(-489.594,36.907,-309.513),57.527,2.651],
	"fit2":[Vector3(-444.912,5.253,-246.),Vector3(-492.867,38.892,-314.328),60.552,3.559],
	"fit3":[Vector3(-447.797,5.81,-254.),Vector3(-497.156,41.621,-320.191),64.654,3.823],
	"fit":[Vector3(-438.804,4.571,-228.887),Vector3(-484.296,33.990,-300.755),53.198,2.303],
	"zero":[Vector3(-437.465,4.670,-223.674),Vector3(-481.937,32.849,-296.669),51.503,0.],
	"street":[Vector3(-455.,5.55,-291.6),Vector3(-482.,12.,-313.),64.],
	"block":[Vector3(-449.,6.5,-259.5),Vector3(-475.,29.,-316.),72.],
	"front":[Vector3(-443.,5.6,-289.3),Vector3(-443.,11.,-305.),66.],
	"side":[Vector3(-397.,5.5,-290.),Vector3(-445.,17.,-310.),52.],
	"west":[Vector3(-506.,6.,-290.),Vector3(-459.,12.,-306.),63.],
	"hall":[Vector3(-474.,6.,-295.),Vector3(-487.,8.,-306.),63.],
	"tower":[Vector3(-464.,7.,-287.),Vector3(-476.,25.,-310.),82.],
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
