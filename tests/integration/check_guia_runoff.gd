extends SceneTree
## Only entry pose and speed are injected. The active race and normal
## physics handle braking, reversing, contact, timing and recovery.
var errors := 0
var shots := ""
var scene: Node3D
var car: ArcadeCar
var path: TrackPath
var director: RaceDirector
var sampled := 0


func _initialize() -> void:
	if OS.get_environment("GUIA_TEST_PROFILE") != "isolated":
		quit(2)
		return
	shots=OS.get_environment("GUIA_RUNOFF_PHOTOS")
	if shots!="" and (not shots.is_absolute_path() or DisplayServer.get_name()=="headless"):
		quit(2)
		return
	call_deferred("_exercise")


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors+=1
		print("FAIL ",message)


func _open(rev: bool) -> void:
	GameConfig.track_id="TRK-15"
	GameConfig.reverse=rev
	GameConfig.car_id="gt"
	GameConfig.time_of_day="night" if rev else "day"
	GameConfig.set_mode_index(0)
	scene=load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	path=scene.get("track_path")
	car=scene.get("car")
	director=scene.get("director")
	(scene.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(scene,"_on_frame"))
	# Race-week direction panels must work with all visual assists off.
	ControlPrefs.racing_line=false
	ControlPrefs.corner_cues=false
	ControlPrefs.brake_level=0
	car.spec.assist_strength=0.
	car.spec.drift_corner_brake=0.


func _place(pos: Vector3, heading: float, kmh: float) -> void:
	scene.call("restart_run")
	director.start(path.length,22.,false)
	scene.set("_progress_index",path.nearest_index(pos))
	var pose:=Transform3D(Basis(Vector3.UP,heading),pos)
	car.reset_to_spawn(pose)
	car.set_input(VehicleInputFrame.new())
	for j in 8:
		await physics_frame
	car.set("_vel",-pose.basis.z*(kmh/3.6))
	car.state.v_fwd=kmh/3.6
	(scene.get("camera") as Node).call("snap_to_target")


func _capture(key: String) -> void:
	if shots=="": return
	paused=true
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	_check(frame!=null and frame.save_png(shots.path_join(key+".png"))==OK,"capture "+key)
	paused=false


func _straight(kmh: int) -> void:
	await _place(Vector3(-615.,3.58,-295.84),PI*.5,kmh)
	var start_hits:=car.telemetry.wall_hits
	var resets:=car.telemetry.resets
	var deepest:=0.
	var air:=0
	var at_gate:=-1
	var drift:=0
	var t0:=director.elapsed
	var sample:=0
	for tick in 510:
		var p:=car.global_position
		deepest=maxf(deepest,-p.x)
		if not car.is_on_floor(): air+=1
		if p.x < -656.:
			var i: int=scene.get("_progress_index")
			if at_gate<0: at_gate=i
			drift=maxi(drift,absi(i-at_gate))
		if shots!="" and kmh==130 and sample<3 and -p.x>=[635.,657.,679.][sample]:
			await _capture("straight-"+str(sample))
			sample+=1
		var f:=VehicleInputFrame.new()
		if p.x<=-648.: f.brake=1.
		else: f.throttle=1.
		scene.call("_on_frame",f)
		await physics_frame
		if car.telemetry.wall_hits>start_hits or (f.brake>0. and car.state.v_fwd<=.5): break
	if kmh==130 or kmh==181:
		print("Exit sunlight ",kmh," ",car.global_position," shadow ",car.sun_cover)
		_check(car.sun_cover>=0. and car.sun_cover<.1,"car stuck in the hotel shadow")
		await _capture("stop-"+str(kmh))
	var ran:=director.elapsed-t0
	print("Straight ",kmh," km/h x ",car.global_position.x," z ",car.global_position.z," deepest ",deepest,
		" air ",air," hits ",car.telemetry.wall_hits-start_hits," progress span ",drift," clock ",ran)
	_check(deepest>659. and car.telemetry.wall_hits==start_hits and resets==car.telemetry.resets,"entry blocked or warped")
	_check(air<=1 and at_gate>=0 and drift<=1 and ran>1. and car.state.speed()<1.,"unstable floor, moving progress or no stop")
	if car.telemetry.wall_hits>start_hits: return
	if kmh==90:
		for tick in 640:
			var f:=VehicleInputFrame.new()
			f.brake=1.
			scene.call("_on_frame",f)
			await physics_frame
			if car.global_position.x > -639.:break
		print("Return ",car.global_position," v ",car.state.v_fwd)
		_check(car.global_position.x> -639. and car.telemetry.wall_hits==start_hits and car.is_on_floor(),"cannot drive back through opening")
	else:
		var count:=director.resets
		scene.call("recover_car")
		await physics_frame
		print("Recover ",car.global_position," penalties ",director.resets-count)
		_check(car.global_position.x> -642. and director.resets==count+1,"recovery advances past missed turn")




func _boundary(end: bool, steering: float) -> void:
	await _place(Vector3(-615.,3.58,-295.84),PI*.5,160)
	var hits:=car.telemetry.wall_hits
	var start_splits:=director.next_checkpoint
	var last:=Vector3.ZERO
	for tick in 460:
		var f:=VehicleInputFrame.new()
		f.throttle=1.
		if car.global_position.x<-662.:
			f.steer=steering
		scene.call("_on_frame",f)
		await physics_frame
		last=car.global_position
		if car.telemetry.wall_hits>hits:
			break
	var detail:="Contact steer "+str(steering)+" at "+str(last)
	print(detail)
	_check(car.telemetry.wall_hits==hits+1 and last.x<=-665.,detail+" not contained")
	if end:
		_check(last.x < -767. and last.x>-770.,detail+" wrong stopping wall")
	else:
		_check(last.x > -758.,detail+" passed a side")
	_check(director.next_checkpoint==start_splits and director.splits_ms.is_empty() and director.elapsed>1.,detail+" unexpected award")
	scene.call("restart_run")
	await physics_frame
	_check(not car.in_runoff() and director.phase==RaceDirector.Phase.COUNTDOWN and director.resets==0,"restart retained escape")


func _drive_away(rev: bool) -> void:
	var road:=car.runoff
	var gate_s:=float(scene.get("lap_length"))-road.right_s if rev else road.left_s
	var index:=path.index_at(gate_s)
	_check(road!=null and road.contains(Vector3(-718.,3.77,-289.)),"missing surveyed escape")
	_check(not road.contains(path.positions[index]),"timed lane inside escape")
	var stamp:=path.positions[index]
	# A slow side entry at the canonical seam works in either route.
	var reference:=GhostRun.new()
	reference.record(20.,stamp,path.headings[index])
	scene.set("ghost_play",reference)
	var p:=road.courses[0][6]
	var heading:=PI*.5
	await _place(Vector3(p.x+3.,p.y+.04,p.z),heading,54.)
	for tick in 220:
		var f:=VehicleInputFrame.new()
		f.throttle=1.
		scene.call("_on_frame",f)
		await physics_frame
		if car.global_position.x<-683.: break
	_check(car.in_runoff() and car.global_position.x<-682., "opening differs in reverse")
	_check(not car.assist_braking and is_nan(float(scene.call("_ghost_gap"))),"spurious driving aid")
	scene.call("_update_ghost",true)
	var marker: Node3D=scene.get("ghost_node")
	_check(marker!=null and not marker.visible and reference.count()>1,"reference still drawn on escape")
	var penalties:=director.penalty_ms
	scene.call("recover_car")
	for j in 4:
		await physics_frame
	scene.call("_update_ghost",true)
	_check(marker.visible and not is_nan(float(scene.call("_ghost_gap"))),"reference not restored")
	var back:=path.nearest_index(car.global_position)
	var s:=path.distance_at(back)
	print("Rejoin rev ",rev," distance ",gate_s-s," spawn ",car.global_position)
	_check(absf(gate_s-s-12.)<1.1 and stamp.distance_to(car.global_position)<15.,"bad recovery pose")
	_check(director.penalty_ms-penalties==RaceDirector.RESET_PENALTY_MS and director.resets==1,"bad recovery penalty")
	var driver:=PathDriver.new(path)
	driver.index=back
	var hits:=car.telemetry.wall_hits
	var goal:=gate_s+112.
	for tick in 1300:
		scene.call("_on_frame",driver.drive(car))
		await physics_frame
		if path.distance_at(int(scene.get("_progress_index")))>=goal: break
	var travelled:=path.distance_at(int(scene.get("_progress_index")))-s
	print("Continued ",travelled," hits ",car.telemetry.wall_hits-hits)
	_check(travelled>120. and hits==car.telemetry.wall_hits and not car.in_runoff(),"could not turn and continue")
	# Holding reset during a timed practice run-up must not skip its gate.
	await _place(Vector3(-630.,3.61,-295.84),PI*.5,67.)
	director.timing_gate=path.length-45.
	var before:=director.elapsed
	for j in 96:
		var f:=VehicleInputFrame.new()
		f.throttle=1.
		scene.call("_on_frame",f)
		await physics_frame
	_check(car.in_runoff() and director.elapsed==before and director.next_checkpoint==0,"practice clock advanced")
	scene.call("recover_car")
	await physics_frame
	_check(not car.in_runoff() and director.resets==0 and director.timing_gate>0.,"practice run-up penalty")


func _wide_line(rev: bool) -> void:
	var length: float=scene.get("lap_length")
	var pos:=path.index_at(length-1910. if rev else 1802.)
	await _place(path.positions[pos]+Vector3.UP*.043,path.headings[pos],39.)
	var hits:=car.telemetry.wall_hits
	var resets:=director.resets
	var driver:=PathDriver.new(path)
	driver.index=pos
	driver.max_speed=10.8
	var beyond:=0.
	var metres:=0.
	var airborne:=0
	var station:=0.
	var off:=0
	var captured:=false
	var sample:=0
	var view:="reverse" if rev else "forward"
	var marks:= [1898.,1880.,1867.] if rev else [1809.,1828.,1843.]
	for tick in 1330:
		var i:=path.nearest_index(car.global_position,driver.index)
		var d:=path.distance_at(i)
		station=length-d if rev else d
		var sign_side:=1. if rev else -1.
		var offset:=(car.global_position-path.positions[i]).dot(path.right(i))*sign_side
		if sample<marks.size() and (station-float(marks[sample]))*sign_side<=0.:
			var guide: Vector4=scene.get("_line_window")
			_check(guide.w==0. and not ControlPrefs.racing_line,"unexpected guidance")
			_check((scene.get_node("Track/RunoffSigns") as MeshInstance3D).is_visible_in_tree(),"missing turn panels")
			await _capture(view+"-"+str(sample))
			print("Cue ",view," station ",station," speed ",car.state.v_fwd*3.6," guide ",guide.w)
			sample+=1
			sampled+=1
		if station>=1855. and station<=1873.:
			beyond=maxf(beyond,offset-path.rail(i))
			if offset>path.rail(i)+car.spec.width*.5:
				metres+=car.state.speed()/60.
				if shots!="" and not captured and station>1859.:
					await _capture("outside-"+("reverse" if rev else "forward"))
					captured=true
		if car.in_runoff():off+=1
		if not car.is_on_floor():airborne+=1
		var look:=station-sign_side*10.
		var line:=2.84*smoothstep(1807.,1834.,look)*(1.-smoothstep(1875.,1906.,look))
		line+=4.51*smoothstep(1834.,1854.,look)*(1.-smoothstep(1863.,1884.,look))
		driver.lane=sign_side*line
		scene.call("_on_frame",driver.drive(car))
		await physics_frame
		if (station<1803. if rev else station>1910.) or car.telemetry.wall_hits>hits:
			break
	print("Hotel arc rev ",rev," station ",station," beyond former wall ",beyond," whole car outside m ",metres,
		" contacts ",car.telemetry.wall_hits-hits," air ",airborne," off ",off)
	_check(sample==marks.size(),"missing approach samples")
	for surface in ["RunoffRoad","RunoffBeams","RunoffWire","RunoffSigns"]:
		var batch:=scene.get_node("Track/" + surface) as MeshInstance3D
		_check(batch.visible and batch.visibility_range_end==335.,
			"restore %s range after warm-up and restart" % surface)
	_check(metres>5. and beyond>1.2 and (station<1804. if rev else station>1909.),"new lane not usable")
	_check(car.telemetry.wall_hits==hits and director.resets==resets and airborne<=1 and off==0,"unwanted diversion")


func _close() -> void:
	scene.queue_free()
	for i in 20:
		await process_frame
	if shots!="":
		OS.delay_msec(180)
		for i in 6:
			await process_frame


func _exercise() -> void:
	await _open(false)
	await _wide_line(false)
	for speed in [90,130,160,181]:
		if shots!="" and speed!=130 and speed!=181: continue
		await _straight(speed)
	if shots=="":
		# Every other assertion uses only the public input path after placement.
		for direction: float in [0.,1.,-1.]:
			await _boundary(direction==0.,direction)
		await _drive_away(false)
	await _close()
	await _open(true)
	await _wide_line(true)
	if shots=="":
		await _drive_away(true)
	await _close()
	_check(sampled==6,"both approach sequences required")
	print("RUNOFF errors ",errors)
	quit(1 if errors else 0)
