extends TestCase

const ALL_ON := {"shadows": true, "msaa_glow": true, "fx": true, "scale": true}


func test_nothing_dropped_at_good_frame_rate() -> void:
	check(QualityLadder.next_step(60.0, ALL_ON) == "", "60 fps keeps everything")
	check(QualityLadder.next_step(40.0, ALL_ON) == "", "exactly 40 fps keeps shadows")


func test_steps_come_in_order() -> void:
	var active := ALL_ON.duplicate()
	var order: Array = []
	for i in 6:
		var s := QualityLadder.next_step(20.0, active)
		if s == "":
			break
		order.append(s)
		active[s] = false
	check(order == ["shadows", "msaa_glow", "fx", "scale"], "order at 20 fps: %s" % str(order))
	check(QualityLadder.next_step(5.0, active) == "", "nothing left to drop")


func test_later_steps_need_lower_frame_rates() -> void:
	var active := ALL_ON.duplicate()
	active["shadows"] = false
	check(QualityLadder.next_step(36.0, active) == "", "36 fps without shadows: keep MSAA")
	check(QualityLadder.next_step(33.0, active) == "msaa_glow", "33 fps: drop MSAA + glow")
	active["msaa_glow"] = false
	check(QualityLadder.next_step(31.0, active) == "", "31 fps: keep effects")
	check(QualityLadder.next_step(29.0, active) == "fx", "29 fps: drop particle effects")
