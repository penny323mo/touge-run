extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var test: TestCase = load("res://tests/unit/test_garage_rigs.gd").new()
	test.call("test_body_clearance_under_combined_braking_and_roll")
	for note in test.notes:
		print(note)
	for message in test.failures:
		print("FAIL ", message)
	print("CLEARANCE ", test.failures.size())
	quit(int(not test.failures.is_empty()))
