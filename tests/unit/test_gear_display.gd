extends TestCase
## Display-only gear/RPM mapping stays sane across the whole speed range.


func test_gear_and_rpm_ranges() -> void:
	var prev_gear := 1
	for kmh in range(0, 181):
		var g := GearDisplay.gear_for(float(kmh))
		var rpm := GearDisplay.rpm_for(float(kmh))
		check(g >= 1 and g <= 5, "gear in 1..5 at %d km/h" % kmh)
		check(g >= prev_gear, "gear never drops as speed rises (%d km/h)" % kmh)
		check(rpm >= GearDisplay.IDLE_RPM and rpm <= GearDisplay.REDLINE_RPM, "rpm in range at %d km/h (%.0f)" % [kmh, rpm])
		prev_gear = g
	check(GearDisplay.gear_for(0.0) == 1 and GearDisplay.gear_for(155.0) == 5, "1st at rest, 5th at top speed")
	check(GearDisplay.rpm_for(47.0) > GearDisplay.rpm_for(49.0), "revs drop on the 1->2 upshift")
	check(GearDisplay.rpm_for(10.0, true) < 5000.0, "reverse rpm bounded")
