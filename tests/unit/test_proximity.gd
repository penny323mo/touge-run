extends TestCase


func test_projected_contact_has_to_precede_the_flag() -> void:
	near(Proximity.catch_time(14.4, 12.0, -0.8, 0.55), 0.0, 0.001, "already over the line by the time we catch up")
	near(Proximity.catch_time(6.0, 12.0, -0.8, 0.50), 0.0, 0.001, "a tie ends at the flag")
	near(Proximity.catch_time(14.4, 12.0, -0.8, 1.6), 1.2, 0.001, "same approach with road to spare")
	near(Proximity.catch_time(4.8, 12.0, -0.8, 0.55), 0.4, 0.001, "real contact immediately before the flag")


func test_time_to_bumper_respects_both_lanes_and_speed() -> void:
	near(Proximity.catch_time(18.0, 12.0, -0.8), 1.5, 0.001, "closing in the same lane")
	near(Proximity.catch_time(9.0, 15.0, 0.32), 0.6, 0.001, "small gap at pace")
	for p: Vector3 in [Vector3(24, 12, 0), Vector3(43, 35, 0), Vector3(6, 3.4, 0),
			Vector3(7, -3, 0), Vector3(11, 15, 0.67), Vector3(0.7, 15, 0), Vector3(-3, 9, -1)]:
		check(Proximity.catch_time(p.x, p.y, p.z) == 0.0, "clear road or out of range " + str(p))
	var mirror := Proximity.new()
	mirror.closing_s = 0.85
	mirror.include(Vector3(1.2, 0.0, 3.0))
	check(mirror.closing_s == 0.85 and mirror.at(1) != Vector2.ZERO, "different front and blind spot events")
	mirror.clear()
	check(mirror.closing_s == 0.0 and mirror.at(1) == Vector2.ZERO, "cleared between frames and when pausing")
