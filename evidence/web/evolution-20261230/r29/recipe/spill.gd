extends SceneTree
## Isolated diagnostic. Reproduce the game's metre-start transform; once
## settled, freeze simulation and compare only the player's light visibility.
## This is a graphics probe, not a measurement of play or browser speed.
func _initialize() -> void:
	var site := OS.get_environment("GUIA_PHOTO_DIR")
	if OS.get_environment("GUIA_TEST_PROFILE")!="isolated" or not site.is_absolute_path() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	call_deferred("shoot",site)


func shoot(site: String) -> void:
	GameConfig.track_id="TRK-15"
	GameConfig.reverse=OS.get_environment("GUIA_WALL")=="stand"
	GameConfig.car_id="gt"
	GameConfig.time_of_day="night"
	GameConfig.weather="clear"
	GameConfig.set_mode_index(0)
	var main: Node3D=load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	while paused:
		await process_frame
	await process_frame
	for node in main.get_children():
		if node is CanvasLayer:
			node.visible=false
	var beam: SpotLight3D=main._headlight
	if beam==null or not beam.visible or not is_equal_approx(beam.spot_range,88.0):
		print("Probe failed at stage 3")
		quit(3)
		return
	root.msaa_3d=Viewport.MSAA_4X
	root.scaling_3d_scale=1.
	var report := []
	var stops := [4238,4248,4256,4272] if GameConfig.reverse else [1774,1812,1836,1856]
	for s in stops:
		paused=false
		main.process_mode=Node.PROCESS_MODE_INHERIT
		main.car.reset_to_spawn(TrackBuilder.spawn_transform(main.track_path,float(s)))
		main.camera.snap_to_target()
		for i in 16:
			await physics_frame
		# Freeze on this physics tick. A variable render step can advance the
		# suspension before the next process frame.
		main.camera.snap_to_target()
		paused=true
		main.process_mode=Node.PROCESS_MODE_DISABLED
		var pos: Vector3=main.car.global_position
		var cam: Transform3D=main.camera.global_transform
		var lamp: Transform3D=beam.global_transform
		if main.camera!=root.get_camera_3d() or absf(pos.distance_to(lamp.origin))>4.:
			print("Probe failed at stage 4")
			quit(4)
			return
		for mode in ["on","off","again"]:
			beam.visible=mode!="off"
			for j in 5:
				await RenderingServer.frame_post_draw
			if main.camera.global_transform!=cam or lamp!=beam.global_transform or pos!=main.car.global_position:
				print("Probe failed at stage 5")
				quit(5)
				return
			var result:=root.get_texture().get_image()
			var file:=site.path_join("%d-%s.png"%[s,mode])
			if result==null or result.save_png(file)!=OK:
				print("Probe failed at stage 6")
				quit(6)
				return
			report.append({"s":s,"image":file.get_file(),"car":[pos.x,pos.y,pos.z],
				"eye":str(cam),"beam":str(lamp),"visible":beam.is_visible_in_tree(),"energy":beam.light_energy,
				"sha256":FileAccess.get_sha256(file),"size":[result.get_width(),result.get_height()]})
			print("BEAM ",s," ",mode," ",pos," ",beam.light_energy," ",beam.is_visible_in_tree())
	var metadata:=FileAccess.open(site.path_join("spill.json"),FileAccess.WRITE)
	metadata.store_line(JSON.stringify({"engine":Engine.get_version_info().string,
		"scene_commit":OS.get_environment("GUIA_PHOTO_COMMIT"),"scene_dirty":OS.get_environment("GUIA_PHOTO_DIRTY")!="0",
		"reverse":main.reverse,"msaa":4 if root.msaa_3d==Viewport.MSAA_4X else -1,"scale":root.scaling_3d_scale,"shots":report},"  "))
	metadata.close()
	paused=false
	main.queue_free()
	for j in 8:
		await process_frame
	quit()
