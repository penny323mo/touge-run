extends SceneTree
## T1 unit-test runner: godot --headless --path . --script tests/run_unit.gd
## Discovers tests/unit/test_*.gd, runs every test_* method, writes JSON + text, exits non-zero on failure.

func _initialize() -> void:
	var dir := DirAccess.open("res://tests/unit")
	var files: Array[String] = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	var total := 0
	var failed := 0
	var results: Array = []
	for f in files:
		var script: GDScript = load("res://tests/unit/" + f)
		if script == null or not script.can_instantiate():
			# A test file that does not parse must fail the run, not silently drop its tests.
			total += 1
			failed += 1
			results.append({"file": f, "test": "<load>", "pass": false, "ms": 0.0, "failures": ["script failed to load"], "notes": []})
			print("FAIL  %s  (script failed to load)" % f)
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var t: TestCase = script.new()
			total += 1
			var t0 := Time.get_ticks_usec()
			t.call(name)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			var ok := t.failures.is_empty()
			if not ok:
				failed += 1
			results.append({"file": f, "test": name, "pass": ok, "ms": ms, "failures": t.failures, "notes": t.notes})
			print("%s  %s::%s  (%.1f ms)" % ["PASS" if ok else "FAIL", f, name, ms])
			for x in t.failures:
				print("      ✗ ", x)
			for x in t.notes:
				print("      · ", x)
	print("\nT1 SUMMARY: %d PASS / %d RUN / %d FAIL" % [total - failed, total, failed])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		var fa := FileAccess.open(out, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"engine": Engine.get_version_info().string, "total": total, "failed": failed, "results": results}, "  "))
	quit(1 if failed > 0 else 0)
