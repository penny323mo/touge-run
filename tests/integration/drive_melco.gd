extends "res://tests/integration/check_guia_runoff.gd"
## Put the whole car beyond the former rail, cross the opening, then drive
## through the return. Only initial pose and initial speed are injected.

var sections := {}


func _prepare(rev: bool, length: float) -> void:
	sections.clear()
	var raw: Array = JSON.parse_string(FileAccess.get_file_as_string("res://game/resources/guia.json")).samples
	var side := -1. if rev else 1.
	for j in range(path.index_at(length-4700. if rev else 4460.),path.index_at(length-4460. if rev else 4700.)):
		var v := path.positions[j]
		var across := path.right(j)*side
		var old: float = raw[raw.size()-j if rev else j][3]
		var row := PackedVector2Array()
		for w: float in [path.rail(j,side),-path.rail(j,-side),old]:
			var p := v+across*w
			row.append(Vector2(p.x,p.z))
		sections[j] = row


func _gap(i: int, pos: Vector2, layer: int, side: float) -> float:
	var closest := INF
	var signed_gap := INF
	for j in range(i-5,i+5):
		var a: Vector2 = sections[j][layer]
		var b: Vector2 = sections[j+1][layer]
		var d := pos-Geometry2D.get_closest_point_to_segment(pos,a,b)
		if d.length_squared()<closest:
			closest = d.length_squared()
			signed_gap = -signf((b-a).cross(d))*side*sqrt(closest)
	return signed_gap


func _pass(rev: bool) -> void:
	var length: float = scene.get("lap_length")
	_prepare(rev,length)
	var pos := path.index_at(length-4660. if rev else 4507.)
	await _place(path.positions[pos]+Vector3.UP*.043,path.headings[pos],33.)
	var hits := car.telemetry.wall_hits
	var resets := director.resets
	var driver := PathDriver.new(path)
	driver.index = pos
	driver.max_speed = 7.74
	var sign_side := -1. if rev else 1.
	var peak := 0.
	var beyond := 0.
	var station := 0.
	var worst := 0
	var air := 0
	var low := INF
	var margin := INF
	var captured := false
	var space := car.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.exclude = [car.get_rid()]
	ray.collision_mask = car.collision_mask
	var last := INF
	var rise := 0.
	var max_gap := 0.
	var count := 0
	for tick in 2000:
		var i := path.nearest_index(car.global_position,driver.index)
		worst = maxi(worst,absi(i-driver.index))
		station = length-path.distance_at(i) if rev else path.distance_at(i)
		var offset := (car.global_position-path.positions[i]).dot(path.right(i))*sign_side
		peak = maxf(peak,offset-path.rail(i))
		if station>=4540. and station<=4628.:
			ray.from = car.global_position + Vector3.UP*.3
			ray.to = car.global_position - Vector3.UP*4.
			var hit := space.intersect_ray(ray)
			_check(not hit.is_empty(),"road beneath car during wide entry")
			if not hit.is_empty():
				var gap_m := car.global_position.y - float(hit.position.y)
				if last != INF:
					rise = maxf(rise,absf(gap_m-last))
				max_gap = maxf(max_gap,gap_m)
				last = gap_m
				count += 1
		# Probe corners and side midpoints of the nominal car rectangle.
		# At an angle the front corner can touch well before the centre.
		var outside := true
		for a: int in [-1,0,1]:
			for b: int in [-1,0,1]:
				if a==0 and b==0: continue
				var p := car.global_transform*Vector3(a*car.spec.width*.5,0.,b*car.spec.length*.5)
				var q := Vector2(p.x,p.z)
				margin = minf(margin,_gap(i,q,0,sign_side))
				margin = minf(margin,_gap(i,q,1,-sign_side))
				if outside and _gap(i,q,2,sign_side)>=0.: outside=false
		if outside:
			beyond += car.state.speed()/60.
			low = minf(low,car.state.speed()*3.6)
			if shots!="" and not captured and beyond>2.:
				await _capture("melco-rev" if rev else "melco-fwd")
				captured = true
		if not car.is_on_floor(): air += 1
		var ahead := station + sign_side*10.
		var target := 1.55*smoothstep(4510.,4539.,ahead)+3.48*smoothstep(4541.,4570.,ahead)
		target -= 5.03*smoothstep(4574.,4590.,ahead)
		driver.lane = sign_side*target
		var input := driver.drive(car)
		# Use the available steering travel with assists disabled.
		if station>=4577. and station<=4615.:
			input.steer = clampf(input.steer*1.58,-1.,1.)
		scene.call("_on_frame",input)
		await physics_frame
		if (station<4508. if rev else station>4658.) or car.telemetry.wall_hits>hits: break
	print("MELCO DRIVE reverse ",rev," station ",station," beyond centre ",peak," whole car m ",beyond,
		" minimum kph across old rail ",low," margin ",margin," hits ",car.telemetry.wall_hits-hits,
		" resets ",director.resets-resets," air ",air," step ",worst)
	print("MELCO EDGE reverse ",rev," ground samples ",count," max gap m ",max_gap," height step m ",rise)
	_check(count>190 and max_gap<.09 and rise<.06,"continuous ground on widened line")
	_check(station<4508. if rev else station>4658.,"incomplete hairpin")
	_check(beyond>=5. and low>21. and margin>.08,"former rail not fully usable")
	_check(car.telemetry.wall_hits==hits and director.resets==resets and air<=1 and worst<=1,
		"contact, reset, missing floor or jump between arms")


func _exercise() -> void:
	for rev in [false,true]:
		await _open(rev)
		await _pass(rev)
		await _close()
	print("MELCO driving errors ",errors)
	quit(1 if errors else 0)
