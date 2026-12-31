extends SceneTree
## Use the same collision world, progress index, rain and timekeeping as the player.
## Headless, --fixed-fps 60, fresh disposable HOME, SHUTO_TEST_PROFILE=isolated.

var errors := 0
var options := OS.get_cmdline_user_args()


func check(ok: bool, message: String) -> void:
	if ok:
		return
	if errors < 12:
		push_error(message)
	errors += 1


func _initialize() -> void:
	if OS.get_environment("SHUTO_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME") + "/"):
		push_error("A disposable profile is required")
		quit(2)
		return
	run.call_deferred()


func run() -> void:
	var def := TrackCatalog.get_def("TRK-18")
	check(def.id == "TRK-18" and TrackCatalog.selectable().count(def)==1 and not TrackCatalog.every().has(def), "special selection")
	if errors:
		quit(1)
		return
	var road := TrackCatalog.build_path(def)
	var n := road.count()
	check(n==6924 and absf(road.length - 13846.593)<.01 and road.closed_survey, "closed C1 length")
	var opposite := road.reversed()
	var back := TrackCatalog.reversed_def(def,road.length)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/resources/trk18.json"))
	check(data.tunnels==def.tunnels and data.overhead.size()==21, "roof intervals")
	var sealed := 0
	var under := 0
	var high := -INF
	var low := INF
	for i in n:
		var j := n-i-1
		var s := road.distance_at(i)
		var rs := opposite.distance_at(j)
		check(road.positions[i]==opposite.positions[j] and road.rail(i)==opposite.rail(j), "same surface on return")
		check(road.right(i).dot(opposite.right(j))<-.9999 and road.curvature[i]==-opposite.curvature[j], "orientation")
		check(road.rail(i)>=3.7499 and road.rail(i)<=6.1751, "actual width")
		var covered := TrackCatalog.in_tunnel(def,s)
		var bridge := TrackCatalog.below_bridge(def,s)
		check(covered==TrackCatalog.in_tunnel(back,rs) and bridge==TrackCatalog.below_bridge(back,rs), "shelter reversed")
		check(not (covered and bridge), "duplicate overhead")
		if covered:
			sealed+=1
			check(absf(TrackBuilder.tunnel_metres(road,def,i)-TrackBuilder.tunnel_metres(opposite,back,j))<.002, "light rows mirror incorrectly")
		if bridge:
			under+=1
		if i:
			check(road.positions[i].distance_to(road.positions[i-1])<2.016, "height discontinuity")
		high=maxf(high,road.positions[i].y)
		low=minf(low,road.positions[i].y)
	check(sealed==1427 and under==981 and low< -9.4 and high>27., "missing level or roof")
	for lamp: Vector2 in road.lamp_posts:
		var d := road.distance_at(roundi(lamp.x))
		check(not TrackCatalog.in_tunnel(def,d) and not TrackCatalog.below_bridge(def,d), "post under bridge")
	print("C1 physical ",road.length," high ",high," low ",low," bores ",sealed," bridges ",under)
	for rev: bool in [false,true]:
		var p := TrackCatalog.build_race_path(def,rev)
		check(p.count()==n+31 and p.positions[11]==p.positions[-21], "single finish runout")
		if errors or options.has("geometry") or options.has("forward" if rev else "reverse"):
			continue
		var chosen := "gt"
		for arg: String in options:
			if arg.begins_with("car="):
				chosen=arg.trim_prefix("car=")
		await drive(def,rev,chosen)
	print("C1 errors ",errors)
	quit(1 if errors else 0)


func drive(def: Dictionary, rev: bool, id: String) -> void:
	var rain := options.has("rain")
	GameConfig.track_id=def.id
	GameConfig.reverse=rev
	GameConfig.car_id=id
	GameConfig.time_of_day="night" if rain else "day"
	for choice: String in ["dawn","dusk"]:
		if not rain and options.has(choice):
			GameConfig.time_of_day=choice
	GameConfig.weather="rain" if rain else ""
	GameConfig.set_mode_index(0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	while paused:
		await process_frame
	var path: TrackPath = main.get("track_path")
	var car: ArcadeCar = main.get("car")
	var director: RaceDirector = main.get("director")
	var track := main.get_node("Track")
	var road := track.get_node("Road") as MeshInstance3D
	var mask: PackedVector2Array = road.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var paint: PackedColorArray = road.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var length: float = main.get("lap_length")
	var surface := track.get_meta("road_material") as ShaderMaterial
	check(surface.get_shader_parameter("hk_route")==3 and track.has_meta("c1_reverse"), "C1 material")
	check(track.has_meta("road_sun")!=rain, "daylight mask")
	check(track.has_meta("c1_domes"), "missing C1 reflection resource")
	if track.has_meta("c1_domes"):
		var dome: Texture2D = track.get_meta("c1_domes")
		check(dome.get_width()==2304 and dome.get_height()==1536, "reflection atlas dimensions")
		var coats: Array = car.get("_coats")
		check(not coats.is_empty(), "unbound paint")
		var grid := path.nearest_index(car.global_position)
		var physical := fposmod(-path.distance_at(grid) if rev else path.distance_at(grid),length)
		for coat: ShaderMaterial in coats:
			check(coat.get_shader_parameter("guia_domes")==dome, "wrong road reflection")
			check(coat.get_shader_parameter("dome_grid")==Vector2(72,48), "wrong reflection tile size")
			check(absf(coat.get_shader_parameter("c1_chainage")-physical)<.01, "grid reflection in wrong direction")
	check_light(track)
	var counts := {}
	for node in track.get_children():
		if node is MeshInstance3D and node.mesh!=null:
			var layer := String(node.name).rstrip("0123456789")
			counts[layer]=int(counts.get(layer,0))+1
	for layer: String in ["bores","deck","district","landmarks","terrain","skyline"]:
		check(counts.has(layer), "missing "+layer)
	check(counts.has("guidance") != rev and counts.has("return")==rev, "one sign direction")
	check(track.has_node("TokyoTree") and not track.has_node("HarbourTree"), "tree layer")
	print("C1 SCENE ",rev," deck ",counts.get("deck",0)," district ",counts.get("district",0),
		" towers ",counts.get("landmarks",0)," tunnels ",counts.get("bores",0))
	var driver := PathDriver.new(path)
	driver.index=path.nearest_index(car.global_position)
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main,"_on_frame"))
	var hits := 0
	var worst := 0
	var min_clear := INF
	var max_speed := 0.
	var min_station := 0.
	var last := -1
	var wet_under := 0
	var daylight := 0
	var tunnels := {}
	var bridges := {}
	var lamp_error := 0.
	var drops := main.get("_rain") as CPUParticles3D
	var loaded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/resources/trk18.json"))
	for step in 60*770:
		if director.phase==RaceDirector.Phase.FINISHED or options.has("scenery"):
			break
		var prev := driver.index
		main.call("_on_frame",driver.drive(car))
		var i := driver.index
		var s := path.distance_at(i)
		worst=maxi(worst,absi(i-prev))
		var offset := absf((car.global_position-path.positions[i]).dot(path.right(i)))
		var margin := path.rail(i)-offset-car.spec.width*.5
		if margin < min_clear:
			min_clear = margin
			min_station = s
		max_speed=maxf(max_speed,car.state.speed()*3.6)
		if car.telemetry.wall_hits>hits:
			hits=car.telemetry.wall_hits
			if hits<=8:
				print("CONTACT ",s," speed ",car.state.speed()*3.6," margin ",margin)
		if step%3600==3599:
			if last==i:
				break
			last=i
			print("PROGRESS ",rev," ",id," ",s)
		await physics_frame
		await process_frame
		if not rain or not drops:
			continue
		var j: int = main.get("_progress_index")
		var at := path.distance_at(j)
		var m := length-at if rev else at
		var raining := drops.visible and drops.emitting
		if raining:
			daylight+=1
		for span: Array in loaded.tunnels:
			if m>span[0]+5. and m<span[1]-5.:
				tunnels[span[0]]=true
				if raining or not main.get("_sheltered") or mask[j*2].x<.99:
					wet_under+=1
				for coat in car._coats:
					var origin: Vector4 = coat.get_shader_parameter("road_anchor")
					lamp_error=maxf(lamp_error,absf(origin.w-(m-span[0])))
				break
		for span: Array in loaded.overhead:
			if m>span[0]+1.5 and m<span[1]-1.5:
				bridges[span[0]]=true
				if raining or not main.get("_sheltered") or mask[j*2].x>.01 or paint[j*2].a>.55:
					wet_under+=1
				break
	if not options.has("scenery"):
		if rain:
			print("RAIN reverse ",rev," bridges ",bridges.size()," tunnels ",tunnels.size()," leaks ",wet_under,
				" outside ",daylight," lamp delta ",lamp_error)
			check(tunnels.size()==6 and bridges.size()==21 and daylight>3000 and not wet_under, "rain coverage")
			check(not car._coats.is_empty() and lamp_error<.005,"lamp station")
		var key := TrackCatalog.run_key(def,rev)
		print("RUN ",key," ",id," time ",director.final_ms()," splits ",director.splits_ms," valid ",director.valid,
			" hits ",hits," resets ",director.resets," max step ",worst," margin ",min_clear," at ",min_station," top ",max_speed)
		check(director.phase==RaceDirector.Phase.FINISHED and director.valid and director.splits_ms.size()==2, "complete lap")
		check(director.resets==0 and hits==0 and worst<=2 and min_clear>0., "contact or discontinuity")
		check(SaveService.best_ms(key,id)>0 and SaveService.best_ms(key,id)<=director.final_ms(),"saved best")
		main.call("restart_run")
		check(director.next_checkpoint==0 and director.splits_ms.is_empty() and director.timed_progress()==0., "restart")
		main.call("set_paused",true)
		var before := director.countdown_left
		for tick in 10:
			await process_frame
		check(director.countdown_left==before,"pause")
		main.call("set_paused",false)
	for player in main.find_children("*","AudioStreamPlayer*",true,false):
		if player.has_method("stop"):
			player.stop()
	main.queue_free()
	await create_timer(.4,true).timeout


func check_light(track: Node) -> void:
	var channel: Vector3 = {"day": Vector3.RIGHT, "dusk": Vector3.UP,
		"dawn": Vector3.BACK, "night": Vector3.ZERO}[GameConfig.time_of_day]
	var solar: Texture2D
	var layers := {}
	for node in track.get_children():
		var layer := String(node.name).rstrip("0123456789")
		if not layer in ["terrain","district","landmarks","skyline"] or layers.has(layer):
			continue
		var material := (node as MeshInstance3D).material_override as ShaderMaterial
		var chart := material.get_shader_parameter("solar") as Texture2D
		check(chart!=null and chart.get_size()==Vector2(1856,1984), "bad roof envelope "+layer)
		check(not solar or solar==chart, "duplicate roof texture "+layer)
		check(material.get_shader_parameter("solar_channel")==channel, "directional light "+layer)
		solar=chart
		layers[layer]=true
	check(layers.size()==4, "incomplete sun coverage")
	var woods := load("res://game/assets/models/trk18_woods.res") as TreeField
	var lit := 0
	for color in woods.colors:
		if color.a>.05:
			lit+=1
	check(woods.colors.size()==4104 and lit==199, "road lights in canopy")
	print("C1 LIGHT ", GameConfig.time_of_day, " layers ", layers.size(), " lit trees ", lit)
