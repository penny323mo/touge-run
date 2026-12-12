class_name SaveService
extends RefCounted
## Local best times (user://, IndexedDB on web). Keyed by track + car. Milliseconds.

## Headless runs (tests) use their own file so automated laps never touch a player's records.
static var PATH: String = "user://touge_save_headless.json" if DisplayServer.get_name() == "headless" else "user://touge_save.json"
static var _data: Dictionary = {}
static var _loaded: bool = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed


static func best_ms(track_id: String, car_id: String) -> int:
	_load()
	return int((_data.get("best", {}) as Dictionary).get(track_id + "|" + car_id, 0))


## The old file and the live cache stay intact until the complete replacement is readable.
static func _commit(candidate: Dictionary) -> bool:
	var tmp := PATH + ".writing"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	var encoded := JSON.stringify(candidate)
	file.store_string(encoded)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if ok and FileAccess.get_file_as_string(tmp) == encoded and DirAccess.rename_absolute(tmp, PATH) == OK:
		_data = candidate
		return true
	DirAccess.remove_absolute(tmp)
	return false


static func _put(candidate: Dictionary, group: String, key: String, value: Variant) -> void:
	if not candidate.has(group):
		candidate[group] = {}
	candidate[group][key] = value


static func replay_slot(track_id: String, car_id: String) -> int:
	_load()
	return int(_data.get("replays", {}).get(track_id + "|" + car_id, 0)) & 1


static func corners(track_id: String, car_id: String) -> Dictionary:
	_load()
	return _data.get("corners", {}).get(track_id + "|" + car_id, {})


## Prepare an inactive replay first. The atomic JSON rename publishes the slot, time,
## splits and corner samples together. Old saves use the original filename (slot 0).
static func save_result(track_id: String, car_id: String, ms: int, points: int, splits: Array = [], elapsed_ms: int = 0, replay: GhostRun = null, samples: Dictionary = {}) -> Dictionary:
	var prev := best_ms(track_id, car_id)
	var faster := ms > 0 and (prev <= 0 or ms < prev)
	var higher := points > best_drift(track_id, car_id)
	var result := {"ok": true, "time": false, "drift": false}
	if not faster and not higher:
		return result
	var next := _data.duplicate(true)
	var key := track_id + "|" + car_id
	var slot := replay_slot(track_id, car_id)
	if faster:
		_put(next, "best", key, ms)
		_put(next, "splits", key, splits.duplicate())
		_put(next, "elapsed", key, elapsed_ms)
		_put(next, "corners", key, samples.duplicate(true))
		if replay != null:
			if not replay.save(track_id, car_id, 1 - slot):
				result.ok = false
				return result
			_put(next, "replays", key, 1 - slot)
	if higher:
		_put(next, "drift", key, points)
	result.ok = _commit(next)
	if faster and replay != null:
		GhostRun.remove_slot(track_id, car_id, slot if result.ok else 1 - slot)
	result.time = faster and result.ok
	result.drift = higher and result.ok
	return result


static func submit(track_id: String, car_id: String, ms: int) -> bool:
	return save_result(track_id, car_id, ms, 0).time


static func best_drift(track_id: String, car_id: String) -> int:
	_load()
	return int((_data.get("drift", {}) as Dictionary).get(track_id + "|" + car_id, 0))


static func submit_drift(track_id: String, car_id: String, points: int) -> bool:
	return save_result(track_id, car_id, 0, points).drift


## Checkpoint times (ms from the start) of the run that holds the record; empty if none stored.
static func best_splits(track_id: String, car_id: String) -> Array:
	_load()
	var v: Variant = (_data.get("splits", {}) as Dictionary).get(track_id + "|" + car_id, [])
	return v if v is Array else []


static func best_elapsed(track_id: String, car_id: String) -> int:
	_load()
	return int((_data.get("elapsed", {}) as Dictionary).get(track_id + "|" + car_id, 0))


static func set_best_splits(track_id: String, car_id: String, splits: Array, elapsed_ms: int = 0) -> bool:
	_load()
	var next := _data.duplicate(true)
	_put(next, "splits", track_id + "|" + car_id, splits.duplicate())
	_put(next, "elapsed", track_id + "|" + car_id, elapsed_ms)
	return _commit(next)


## "+0.321" / "-0.214": a time difference in seconds with its sign.
static func format_delta(ms: int) -> String:
	return "%s%.3f" % ["-" if ms < 0 else "+", absf(ms) / 1000.0]


## Player options (e.g. "music"). Unknown keys return the given default.
static func option(key: String, default: bool) -> bool:
	_load()
	return bool((_data.get("options", {}) as Dictionary).get(key, default))


static func set_options(values: Dictionary) -> bool:
	_load()
	var next := _data.duplicate(true)
	for key: String in values:
		_put(next, "options", key, values[key])
	return _commit(next)


static func set_option(key: String, value: bool) -> bool:
	return set_options({key: value})


## Whole-number settings (e.g. the last versus level picked in the menu).
static func number(key: String, default: int) -> int:
	_load()
	return int((_data.get("options", {}) as Dictionary).get(key, default))


static func set_number(key: String, value: int) -> bool:
	return set_options({key: value})


static func format_ms(ms: int) -> String:
	if ms <= 0:
		return "--'--\"---"
	return "%d'%02d\"%03d" % [ms / 60000, (ms / 1000) % 60, ms % 1000]


## Player action "clear records": drops times, drift scores and checkpoint times but keeps options
## (music, language, view). Ghost files are removed by the caller (GhostRun.wipe).
static func clear_records() -> bool:
	_load()
	var next := _data.duplicate(true)
	for k: String in ["best", "drift", "splits", "elapsed", "corners", "replays"]:
		next.erase(k)
	var options: Dictionary = next.get("options", {})
	options.erase("rally_best_m")
	for key: String in options.keys():
		if key.begins_with("daily_rally_"):
			options.erase(key)
	return _commit(next)


## Test helper: forget everything in memory and on disk for the current PATH.
static func wipe() -> void:
	_data = {}
	_loaded = true
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
