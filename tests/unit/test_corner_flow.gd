extends TestCase


func _course() -> TrackPath:
	return TrackPath.from_segments([["S", 60.0, 0.0], ["L", 50.0, 60.0, 0.0],
		["S", 30.0, 0.0], ["R", 50.0, 55.0, 0.0], ["L", 50.0, 60.0, 0.0], ["S", 50.0, 0.0]])


func _sample(speed: float) -> CarTelemetry:
	var t := CarTelemetry.new()
	t.speed_kmh = speed
	t.forward_speed_mps = speed / 3.6
	t.on_ground = true
	return t


func _run(flow: CornerFlow, turn: CornerFlow.Turn, speed: float, fault := "") -> int:
	var awards := 0
	var centre := (turn.start + turn.end) / 2
	var t := _sample(speed)
	# 2 m samples at 24 m/s, 5 physics ticks per sample.
	for i in range(turn.start - 1, turn.clear + 1):
		for j in 5:
			t.on_ground = not (fault == "air" and i == centre)
			t.slip_angle_deg = 0
			t.drift_state = "GRIP"
			if (fault == "slide" and abs(i - centre) < 4) or fault == "spin":
				t.drift_state = "DRIFTING"
				t.slip_angle_deg = 22.0 if fault == "slide" else 47.0
			if fault == "reset" and i == centre:
				flow.break_chain()
			var impact := (fault == "hit" and i == centre) or (fault == "late" and i == turn.clear - 1)
			var idx := i - 2 if fault == "wrongway" and i == centre else i
			var heading := 0.6 if fault == "understeer" and i >= turn.end else 1.0
			var lateral := 3.0 if fault in ["sideways", "parallel"] else 0.0
			if flow.observe(1.0 / 60.0, idx, t, heading, impact, lateral, 2.1 if fault == "sideways" else 0.0):
				awards += 1
	return awards


func test_completed_grip_and_drift_and_reset() -> void:
	var f := CornerFlow.new(_course(), CarSpec.new())
	check(f.turns.size() == 2 and f.turns[0].left and not f.turns[1].left and f.turns[1].linked, "two linked turns share an exit")
	f.reset(f.turns[0].start - 2)
	check(_run(f, f.turns[0], 86) == 1 and f.clean == 1 and f.kmh == 86, "one settled exit")
	for i in range(f.turns[0].clear + 1, f.turns[1].start - 1):
		f.observe(0.09, i, _sample(86), 1.0, false)
	check(_run(f, f.turns[1], 86, "slide") == 1 and f.slides == 1 and f.chain == 2, "controlled slide adds one link")
	f.break_chain()
	check(f.chain == 0 and f.best == 2 and f.age > CornerFlow.SHOW_S, "impact cancels the cue but preserves best")
	f.reset(0)
	check(f.best == 0 and f.clean == 0 and f.slides == 0 and f.kmh == 0, "clean restart")


func test_failed_bends_do_not_praise_or_repeat() -> void:
	var f := CornerFlow.new(_course(), CarSpec.new())
	var bend := f.turns[0]
	for fault in ["hit", "late", "slow", "spin", "air", "reset", "wrongway", "understeer", "sideways"]:
		f.reset(bend.start - 2)
		check(_run(f, bend, 35 if fault == "slow" else 86, fault) == 0 and f.best == 0, "no award after %s" % fault)
	f.reset(bend.start - 2)
	check(_run(f, bend, 86, "parallel") == 1, "a fast parallel line near the rail is fine")
	f.reset(bend.start + 3)
	check(_run(f, bend, 86) == 0, "joining midway and reversing cannot claim this corner")
	f.reset(0)
	check(not f.observe(0.016, bend.clear, _sample(86), 1.0, false), "teleport through bend is rejected")
	check(_run(f, bend, 86) == 0, "cannot replay the gate")


func test_surface_grip_and_reverse() -> void:
	var spec := CarSpec.new()
	var f := CornerFlow.new(_course(), spec)
	f.reset(f.turns[0].start - 2)
	check(_run(f, f.turns[0], 52) == 0, "rolling slowly under the dry limit does not count")
	spec.max_lateral_accel = 6.0
	f = CornerFlow.new(_course(), spec)
	f.reset(f.turns[0].start - 2)
	check(_run(f, f.turns[0], 52) == 1, "judge the same road by available grip")
	f = CornerFlow.new(_course().reversed(), spec)
	check(f.turns.size() == 2 and not f.turns[1].left, "reversed approach and direction")


func test_link_goals_stop_at_the_last_reachable_group() -> void:
	var path := _course()
	var f := CornerFlow.new(path, CarSpec.new())
	check(f.available(0, path.count() - 1) == 2, "two complete groups")
	check(f.available(path.index_at(65), path.count() - 1) == 1, "launch inside turn")
	check(f.available(0, f.turns[1].clear) == 1, "crossing the flag is not an extra award")
	check(CornerFlow.next_link(0, 2) == 2 and CornerFlow.next_link(2, 2) == 0, "short course has an achievable goal")
	check(CornerFlow.next_link(2, 9) == 3 and CornerFlow.next_link(6, 9) == 7, "three, then one extra group")


func test_bend_drill_is_a_real_recent_turn() -> void:
	var gates := PackedFloat32Array([121.,330.])
	var track := TrackPath.from_segments([["S",110.,0.],["L",42.,80.,0.],["S",32.,0.],
			["R",100.,9.,0.],["S",210.,0.],["R",65.,52.,0.],["S",170.,0.]])
	var coach := CornerCoach.new(track,22.,track.length-40.)
	check(coach.recent_bend(track,gates)==null,"grid has no practice target")
	for i in range(track.index_at(22.),track.count()):
		var s := track.distance_at(i)
		coach.observe(s,100*i,84.+float(i%6))
		if i in [track.index_at(134.),track.index_at(223.),track.index_at(342.),track.index_at(467.)]:
			var turn := coach.recent_bend(track,gates)
			if i==track.index_at(342.):
				check(turn==null,"old turn expires on the long straight")
			elif i==track.index_at(467.):
				check(turn!=null and turn.corner==3 and turn.sector==3 and not turn.left,"right-hand entry supersedes the old turn, original numbering")
			else:
				check(turn!=null and turn.corner==1 and turn.sector==1 and turn.left,"use entry gate, not the current sector or a nine degree kink")
				check(turn!=coach.bends[0] and coach.bends[0].sector==0,"pause preview never edits the finish recommendation")
				check(turn!=null and turn.speeds.is_empty()==(i==track.index_at(134.)),"no fake minimum, exit or time from an incomplete turn")
	coach.reset(22.)
	coach.observe(146.,7300,101.)
	check(coach.recent_bend(track,gates)==null,"teleport over entry is never an observed turn")
	coach.reset(22.)
	for i in range(track.index_at(22.),track.index_at(180.)):
		coach.observe(track.distance_at(i),100*i,84.)
	coach.observe(244.,8200,28.)
	check(coach.recent_bend(track,gates)==null,"do not revive a sample across a progress jump")
	coach.reset(22.)
	check(coach.recent_bend(track,gates)==null,"no stale offer after restart")


func test_recent_bend_guia_does_not_renumber_the_measured_corners() -> void:
	for backwards in [false,true]:
		var path := TrackCatalog.build_path(TrackCatalog.MACAU,backwards)
		var coach := CornerCoach.new(path,22.,path.length-40.)
		var gates := PackedFloat32Array([2000.,4000.])
		var seen := {}
		for i in range(path.index_at(22.),path.count()):
			var s := path.distance_at(i)
			coach.observe(s,72*i,121.)
			if i%3!=0:
				continue
			var turn := coach.recent_bend(path,gates)
			if turn==null:
				continue
			seen[turn.corner]=true
			check(turn.start_s<=s and s<=turn.finish_s+120. and turn.start_s==coach.bends[turn.corner-1].start_s,"same course coordinate and original number")
			check(turn.left==(path.curvature[path.index_at(turn.start_s)]>0.),"correct travel direction")
		check(seen.size()>=18 and seen.size()<coach.bends.size(),"each direction includes meaningful turns, not every short sample")
		if not backwards:
			check(seen.has(3) and not seen.has(8),"Lisboa is T3 and the small post-hill change is not a useful turn")
