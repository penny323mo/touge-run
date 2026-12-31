extends "res://tests/integration/drive_melco.gd"
## Real interval from rest. Inherit only the surveyed old/new rail probes,
## assertions and scene teardown. Never use the parent's injected-speed setup.
var dest := OS.get_environment("MELCO_PROOF")
var plan := OS.get_environment("MELCO_PLAN")
var rows := []
var photo := OS.get_environment("MELCO_CAMERA")=="1"
const FOCUS := 4567.25


func open_test(rev: bool) -> void:
	GameConfig.track_id="TRK-15"
	GameConfig.reverse=rev
	GameConfig.car_id="gt"
	GameConfig.time_of_day="day"
	GameConfig.weather=""
	GameConfig.set_mode_index(0)
	scene=load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	while paused:
		await process_frame
	path=scene.get("track_path")
	car=scene.get("car")
	director=scene.get("director")
	(scene.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(scene,"_on_frame"))
	_prepare(rev,scene.get("lap_length"))


# Actual window-rendered game images. Freeze between physics inputs.
# No further simulation ticks are required to read the same moment.
func photograph(key: String, station: float, tick: int) -> void:
	paused=true
	var chase := scene.get("camera") as Camera3D
	var layer := scene.get("hud") as Control
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	_check(frame!=null and frame.save_png(dest.path_join(key+"-driver.png"))==OK,"capture "+key)
	var fixed:=Camera3D.new()
	fixed.fov=44.
	fixed.near=.12
	fixed.far=1000.
	scene.add_child(fixed)
	var c := TrackCatalog.build_path(TrackCatalog.MACAU)
	var i:=c.index_at(FOCUS)
	var at:=c.positions[i]+c.right(i)*2.6
	fixed.global_position=at-c.forward(i)*10.5-c.right(i)*2.35+Vector3.UP*7.5
	fixed.look_at(at,Vector3.UP)
	fixed.current=true
	layer.visible=false
	for n in 5:
		await RenderingServer.frame_post_draw
	frame=root.get_texture().get_image()
	_check(frame!=null and frame.save_png(dest.path_join(key+"-rail.png"))==OK,"capture "+key)
	print("PHOTO ",key," tick ",tick," at ",station," camera ",fixed.global_transform," fov ",fixed.fov," size ",frame.get_size())
	layer.visible=true
	chase.current=true
	fixed.queue_free()
	paused=false


func segment(opts: Dictionary) -> Dictionary:
	var rev: bool = opts.rev
	var side := -1. if rev else 1.
	var length: float = scene.get("lap_length")
	var start := path.index_at(length-4671. if rev else 4491.)
	var level: int = opts.level
	ControlPrefs.steer_level=level
	ControlPrefs.brake_level=level
	ControlPrefs.drift_assist=true
	ControlPrefs.auto_gas=false
	scene.call("_apply_controls",false)
	scene.call("restart_run")
	director.start(path.length,path.distance_at(start),false)
	scene.set("_progress_index",start)
	car.reset_to_spawn(Transform3D(Basis(Vector3.UP,path.headings[start]),path.positions[start]+Vector3.UP*.043))
	scene.call("_on_frame",VehicleInputFrame.new())
	var speed0 := car.state.speed()
	var driver := PathDriver.new(path)
	driver.index=start
	var score: DriftScore=scene.get("drift_score")
	var initial_hits := car.telemetry.wall_hits
	var initial_resets := car.telemetry.resets
	var frame := 0
	var captured := false
	var trigger := -1
	var consecutive := 0
	var maximum := 0
	var inside := 0
	var whole := 0
	var crossing := 0
	var best := 0
	var old_peak := -INF
	var max_speed_err := 0.
	var slip_max := 0.
	var station := 0.
	var minimum := INF
	var touch := 0
	var lost := 0
	var off_line := 0
	var braking := 0
	var coast := 0
	var buffer := PackedStringArray()
	var pulse_v := 0.
	var post_v := 0.
	var drift_first := -1
	var drift_last := -1
	var valid_end := false
	var pulse: float = opts.trigger
	var details: bool = opts.get("save",false)
	var wall: bool = opts.get("wall",false)
	var min_speed := INF
	var max_speed := 0.
	var body_count := 0
	var solo := 0
	var lost_before := 0.
	var close_ticks := 0
	var drift_total := 0
	var hit_step := -1
	var peak_jump := 0
	var was_air := 0
	var bank_tick := -1
	var last_total := 0
	for tick in 2500:
		frame=tick
		var i := path.nearest_index(car.global_position,driver.index)
		peak_jump=maxi(peak_jump,absi(i-driver.index))
		var d := path.distance_at(i)
		var along := (car.global_position-path.positions[i]).dot(path.forward(i))
		station = length-d-along if rev else d+along
		var offset := side*(car.global_position-path.positions[i]).dot(path.right(i))
		var v := car.state.speed()
		var t := car.telemetry
		var p := car.global_position
		var centre := -_gap(i,Vector2(p.x,p.z),2,side)
		old_peak = maxf(old_peak,centre)
		var drift := tick>0 and t.drift_state=="DRIFTING" and absf(t.slip_angle_deg)>=8. and t.speed_kmh>=40.
		var max_error := absf(v-(car.get("_vel") as Vector3).length())*3.6
		if tick>0 and t.on_ground and t.wall_hits==initial_hits and not car.scraping_wall():
			max_speed_err=maxf(max_speed_err,max_error)
		if tick>10 and not car.is_on_floor(): was_air+=1
		if score.lost_age<lost_before: lost+=1
		lost_before=score.lost_age
		if score.total>last_total:
			bank_tick=tick
			last_total=score.total
		if score.close: close_ticks+=1
		if car.scraping_wall(): touch+=1
		if car.in_runoff(): off_line+=1
		var wheel_edge := -INF
		var far_edge := INF
		var margin := INF
		if details or drift:
			for a in [-1,0,1]:
				for b in [-1,0,1]:
					if a==0 and b==0: continue
					var x := car.global_transform*Vector3(a*car.spec.width*.5,0.,b*car.spec.length*.5)
					var q := Vector2(x.x,x.z)
					margin=minf(margin,minf(_gap(i,q,0,side),_gap(i,q,1,-side)))
					var gap := -_gap(i,q,2,side)
					wheel_edge=maxf(wheel_edge,gap)
					far_edge=minf(far_edge,gap)
			minimum=minf(minimum,margin)
		if drift:
			drift_total+=1
		if photo and not captured and trigger>=0 and tick>=trigger+15:
			captured=true
			await photograph(opts.name,station,tick)
		if drift and trigger>=0 and tick>trigger and tick<=trigger+90:
			inside+=1
			slip_max=maxf(slip_max,absf(t.slip_angle_deg))
			if centre>0.: crossing+=1
			if far_edge>0.: whole+=1
			if wheel_edge>0.: body_count+=1
			consecutive+=1
			maximum=maxi(maximum,consecutive)
			solo = solo+1 if centre>0. else 0
			best=maxi(best,solo)
			if drift_first<0: drift_first=tick
			drift_last=tick
			min_speed=minf(min_speed,t.speed_kmh)
			max_speed=maxf(max_speed,t.speed_kmh)
		else:
			consecutive=0
			solo=0
		if trigger<0 and side*(station-pulse)>=0.:
			trigger=tick
			pulse_v=t.speed_kmh
		var age := tick-trigger if trigger>=0 else -1
		if age==30: post_v=t.speed_kmh
		var ahead := station+side*float(opts.get("lead",10.))
		var target := 1.55*smoothstep(4510.,4539.,ahead)+3.48*smoothstep(4541.,4570.,ahead)
		target-=5.03*smoothstep(4574.,4590.,ahead)
		target*=opts.lane
		driver.lane=side*target
		driver.max_speed=opts.drive if (station<4582. if rev else station<4577.) else 7.74
		var f:=driver.drive(car)
		if station>=4577. and station<=4615.:
			f.steer=clampf(f.steer*1.58,-1.,1.)
		if age>=0 and age<opts.hold:
			f.drift=true
			f.steer=side*float(opts.flick)
			f.throttle=1.
			f.brake=0.
		if wall and age>=0:
			f.steer=side
			f.throttle=1.
			f.brake=0.
		var requested := f.brake
		var requested_throttle := f.throttle
		scene.call("_on_frame",f)
		var actual := car.input_frame
		if age>=0 and age<30:
			if requested>0.: braking+=1
			if actual.brake>requested+.0001 or car.assist_braking: coast+=1
		if details:
			buffer.append("%d,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%s,%d,%.6f,%d,%d,%d,%d,%d,%.7f,%.5f,%.5f,%.5f,%.5f,%.5f,%d,%d,%d"%[tick,station,offset,centre,wheel_edge,far_edge,margin,v*3.6,t.slip_angle_deg if tick>0 else 0.,t.drift_state if tick>0 else "GRID",int(drift),score.chain,score.total,int(score.close),t.wall_hits-initial_hits,int(car.scraping_wall()),director.penalty_ms,max_error,f.steer,requested_throttle,requested,actual.throttle,actual.brake,int(actual.drift),int(car.assist_braking),int(tick>0 and t.on_ground)])
		if t.wall_hits>initial_hits:
			if hit_step<0: hit_step=tick
			if tick>=hit_step+4: break
		if (station<4499. if rev else station>4660.):
			valid_end=true
			break
		await physics_frame
	if details:
		var file:=FileAccess.open(dest.path_join(opts.name+".csv"),FileAccess.WRITE)
		file.store_line("tick,station_m,offset_m,outside_centre_m,outside_farthest_m,outside_nearest_m,rail_margin_m,kmh,slip_deg,state,drift,chain,total,close,hits,scrape,penalty_ms,post_step_velocity_delta_kmh,steer,gas,brake,applied_gas,applied_brake,handbrake,assist_scrub,ground")
		file.store_line("\n".join(buffer))
		file.close()
	return {"name":opts.name,"params":opts,"speed0":speed0,"finish":valid_end,"end":station,"frames":frame+1,"elapsed":director.elapsed,"step":peak_jump,
		"drift":inside,"span":maximum,"wide":crossing,"held":best,"whole":whole,"body":body_count,"peak":old_peak,"slip":slip_max,"hit_tick":hit_step,
		"v0":pulse_v,"v30":post_v,"brake":braking,"assist":coast,"vel_error":max_speed_err,"first":drift_first,"last":drift_last,
		"trigger":trigger,"slow":min_speed if inside else 0.,"fast":max_speed,"score":score.total,"lost":lost,"wall":touch,"off":off_line,"close":close_ticks,"drift_total":drift_total,
		"bank":bank_tick,"hits":car.telemetry.wall_hits-initial_hits,"penalty":director.penalty_ms,"air":was_air,
		"margin":minimum if is_finite(minimum) else null,"resets":director.resets+car.telemetry.resets-initial_resets}


func _exercise() -> void:
	if not dest.is_absolute_path() or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME")+"/"):
		quit(2)
		return
	var cases: Array=JSON.parse_string(FileAccess.get_file_as_string(plan))
	if photo:
		root.msaa_3d=Viewport.MSAA_4X
		root.scaling_3d_scale=1.
	for reverse in [false,true]:
		var ready := false
		for opts: Dictionary in cases:
			if opts.rev!=reverse: continue
			if not ready:
				await open_test(reverse)
				ready=true
			var out:=await segment(opts)
			rows.append(out)
			print("SUMMARY ",JSON.stringify(out))
		if ready:
			for emitter in scene.find_children("*","AudioStreamPlayer*",true,false):
				emitter.stop()
			await _close()
			if photo:
				OS.delay_msec(250)
				for i in 8:
					await process_frame
	var file:=FileAccess.open(dest.path_join("runs.json"),FileAccess.WRITE)
	file.store_line(JSON.stringify(rows,"  "))
	file.close()
	print("COMPLETE ",rows.size())
	quit(int(errors!=0))
