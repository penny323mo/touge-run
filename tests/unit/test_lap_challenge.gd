extends TestCase


func test_score_can_be_shared_without_checkpoints() -> void:
	var run := LapChallenge.parse("TRK-01", "gt", "89497", "")
	check(run != null and run.target == 89497 and run.gates.is_empty(), "time only by default")
	check(run.compare(89497) == 0 and run.compare(89496) == -1 and run.compare(89498) == 1, "millisecond win, draw, loss")
	check(LapChallenge.parse("TRK-01L", "coupe", "125000", "") != null, "long variant")
	check(LapChallenge.parse("TRK-14", "tofu", "89000", "") != null, "other car and road")


func test_gates_and_clock_use_the_correct_reference() -> void:
	var run := LapChallenge.parse("TRK-01", "gt", "92000", "26000.59000.90000")
	check(run != null and run.gates == [26000, 59000, 90000], "the first driver incurred two seconds")
	check(run.sectors == [26000, 33000, 31000], "split times should not count the penalty")
	check(run.compare(91500) == -500, "total race time includes the penalty")
	check(LapChallenge.encode_gates([26000, 59000], 90000) == "26000.59000.90000", "same bounds on output")
	check(LapChallenge.encode_gates([26000], 90000) == "", "partial times are not offered")


func test_bad_lap_link_is_inert() -> void:
	for mark: String in ["", "0", "-1", "+123", " 83000", "1e4", "800.0", "12:3", "00257", "999999999999999999", "5000?auto=1"]:
		check(LapChallenge.parse("TRK-01", "gt", mark, "") == null, "reject invalid number %s" % mark)
	for gates: String in ["100.120", "100...400", "100.100.400", "120.92.380", "0.100.400", "1.3.401", "2.3.399", "0.1.2.3", "2.a.400"]:
		check(LapChallenge.parse("TRK-01", "gt", "400", gates) == null, "reject inconsistent times %s" % gates)
	check(LapChallenge.parse("TRK-99", "gt", "82000", "") == null, "no fallback course")
	check(LapChallenge.parse("TRK-01", "unknown", "82000", "") == null, "no fallback car")
