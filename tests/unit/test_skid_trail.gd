extends TestCase


func test_strip_grows_by_distance_and_breaks_when_the_tyre_grips() -> void:
	var t := SkidTrail.new()
	check(not t.lay(Vector3.ZERO, Vector3.RIGHT, 0.0), "no slide = no mark")
	check(t.lay(Vector3.ZERO, Vector3.RIGHT, 1.0), "first point of a slide")
	check(not t.lay(Vector3(0, 0, -0.2), Vector3.RIGHT, 1.0), "too close to the last point: nothing added")
	for i in range(1, 6):
		t.lay(Vector3(0, 0, -i * 1.0), Vector3.RIGHT, 1.0)
	check(t.points.size() == 6 and t.quad_count() == 5, "six points = five quads (%d / %d)" % [t.points.size(), t.quad_count()])
	t.lay(Vector3(0, 0, -6.0), Vector3.RIGHT, 0.0)          # grip regained
	t.lay(Vector3(0, 0, -30.0), Vector3.RIGHT, 0.8)         # next slide, further down the road
	t.lay(Vector3(0, 0, -31.0), Vector3.RIGHT, 0.8)
	check(t.points.size() == 8 and t.quad_count() == 6, "two slides are not joined across the gap (%d quads)" % t.quad_count())
	var p: Dictionary = t.points[0]
	check(is_equal_approx((p["r"] as Vector3).x - (p["l"] as Vector3).x, SkidTrail.HALF_WIDTH * 2.0), "strip is as wide as the mark")
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	t.append_to(verts, cols, Color(0, 0, 0, 0.6))
	check(verts.size() == 36 and cols.size() == 36, "six quads = 36 vertices")
	var longest := 0.0
	for k in range(0, verts.size(), 3):
		longest = maxf(longest, maxf(verts[k].distance_to(verts[k + 1]), verts[k + 1].distance_to(verts[k + 2])))
	check(longest < 2.0, "no triangle spans the gap between the slides (%.1f m)" % longest)
	t.clear()
	check(t.points.is_empty() and t.quad_count() == 0, "clear wipes the road")


func test_buffer_is_capped_and_the_oldest_rubber_fades() -> void:
	var t := SkidTrail.new()
	for i in SkidTrail.CAPACITY + 60:
		t.lay(Vector3(0, 0, -i * 1.0), Vector3.RIGHT, 1.0)
	check(t.points.size() == SkidTrail.CAPACITY, "never more than CAPACITY points")
	check(bool(t.points[0]["start"]) and t.quad_count() == SkidTrail.CAPACITY - 1, "the strip restarts cleanly at the oldest kept point")
	check(t.age_alpha(0) == 0.0 and t.age_alpha(SkidTrail.CAPACITY - 1) == 1.0, "oldest point invisible, newest at full strength")
	check(t.age_alpha(10) < t.age_alpha(30), "fade is gradual over the tail")
	var fresh := SkidTrail.new()
	fresh.lay(Vector3.ZERO, Vector3.RIGHT, 1.0)
	fresh.lay(Vector3(0, 0, -1), Vector3.RIGHT, 1.0)
	check(fresh.age_alpha(0) == 1.0, "a short new mark is not faded")


func test_marks_only_for_real_slides() -> void:
	check(CarFx.mark_strength(0.1, 120.0, true, false) == 0.0, "ordinary cornering leaves the road clean")
	check(CarFx.mark_strength(0.8, 120.0, false, true) == 0.0, "no marks in the air")
	check(CarFx.mark_strength(0.8, 10.0, true, true) == 0.0, "nor at walking pace")
	check(CarFx.mark_strength(0.9, 120.0, true, true) == 1.0, "a full slide marks at full strength")
	check(CarFx.mark_strength(0.9, 120.0, true, false) < 1.0 and CarFx.mark_strength(0.9, 120.0, true, false) > 0.0, "a heavy stop marks a little lighter")


func test_engine_layers_crossfade_with_revs() -> void:
	var idle := CarFx.engine_mix(900.0, 0.0)
	check(idle.x > 0.0 and idle.y < 0.01 and idle.z == 0.0, "idle: the low recording alone (%s)" % str(idle))
	var mid := CarFx.engine_mix(3500.0, 1.0)
	check(mid.x < 0.01 and mid.y > 0.3 and mid.z == 0.0, "mid revs on throttle: the mid recording (%s)" % str(mid))
	var top := CarFx.engine_mix(7200.0, 1.0)
	check(top.y > 0.0 and top.z > 0.12, "near the limiter: mid recording plus the synthesized top end (%s)" % str(top))
	check(CarFx.engine_mix(3500.0, 0.0).y < mid.y, "off the throttle the note drops")
	for r in range(800, 8000, 100):
		var m := CarFx.engine_mix(float(r), 1.0)
		check(m.x + m.y + m.z > 0.3, "never a hole in the sound (%d rpm: %s)" % [r, str(m)])
	check(ResourceLoader.exists("res://game/assets/audio/engine_low.res") and ResourceLoader.exists("res://game/assets/audio/engine_mid.res") and ResourceLoader.exists("res://game/assets/audio/skid_rec.res"), "the recorded loops are packed")



func test_smoke_and_squeal_only_in_a_real_slide() -> void:
	check(not CarFx.is_sliding("GRIP", 4.0, 100.0), "ordinary cornering: no smoke, no squeal")
	check(not CarFx.is_sliding("INITIATING", 12.0, 100.0), "the flick into a drift: not yet")
	check(not CarFx.is_sliding("DRIFTING", 5.0, 100.0), "a drift state with the car barely sideways: no")
	check(not CarFx.is_sliding("DRIFTING", 20.0, 20.0), "walking pace: no")
	check(CarFx.is_sliding("DRIFTING", 20.0, 90.0), "sideways at speed: yes")
	check(CarFx.skid_gain(1.0) > CarFx.engine_mix(5000.0, 1.0).y, "a full slide is louder than the engine")


func test_auto_stop_is_not_hard_player_braking() -> void:
	near(CarFx.brake_squeal(1.0, 102.0, false), 0.6, 0.001, "driver lockup is unchanged")
	near(CarFx.brake_squeal(1.0, 102.0, true), 0.0, 0.001, "no artificial lockup on the results card")
	near(CarFx.brake_squeal(1.0, 20.0, false), 0.0, 0.001, "parking speeds stay quiet")
