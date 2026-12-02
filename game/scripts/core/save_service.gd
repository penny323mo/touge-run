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


## Stores the time if it beats the previous best. Returns true when it is a new record.
static func submit(track_id: String, car_id: String, ms: int) -> bool:
	_load()
	if ms <= 0:
		return false
	var prev := best_ms(track_id, car_id)
	if prev > 0 and ms >= prev:
		return false
	if not _data.has("best"):
		_data["best"] = {}
	(_data["best"] as Dictionary)[track_id + "|" + car_id] = ms
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_data))
	return true


static func best_drift(track_id: String, car_id: String) -> int:
	_load()
	return int((_data.get("drift", {}) as Dictionary).get(track_id + "|" + car_id, 0))


## Stores the drift score if it beats the previous best. Returns true when it is a new best.
static func submit_drift(track_id: String, car_id: String, points: int) -> bool:
	_load()
	if points <= 0 or points <= best_drift(track_id, car_id):
		return false
	if not _data.has("drift"):
		_data["drift"] = {}
	(_data["drift"] as Dictionary)[track_id + "|" + car_id] = points
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_data))
	return true


## Checkpoint times (ms from the start) of the run that holds the record; empty if none stored.
static func best_splits(track_id: String, car_id: String) -> Array:
	_load()
	var v: Variant = (_data.get("splits", {}) as Dictionary).get(track_id + "|" + car_id, [])
	return v if v is Array else []


static func best_elapsed(track_id: String, car_id: String) -> int:
	_load()
	return int((_data.get("elapsed", {}) as Dictionary).get(track_id + "|" + car_id, 0))


static func set_best_splits(track_id: String, car_id: String, splits: Array, elapsed_ms: int = 0) -> void:
	_load()
	if not _data.has("splits"):
		_data["splits"] = {}
	(_data["splits"] as Dictionary)[track_id + "|" + car_id] = splits
	if not _data.has("elapsed"):
		_data["elapsed"] = {}
	(_data["elapsed"] as Dictionary)[track_id + "|" + car_id] = elapsed_ms
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_data))


## "+0.321" / "-0.214": a time difference in seconds with its sign.
static func format_delta(ms: int) -> String:
	return "%s%.3f" % ["-" if ms < 0 else "+", absf(ms) / 1000.0]


## Player options (e.g. "music"). Unknown keys return the given default.
static func option(key: String, default: bool) -> bool:
	_load()
	return bool((_data.get("options", {}) as Dictionary).get(key, default))


static func set_option(key: String, value: bool) -> void:
	_load()
	if not _data.has("options"):
		_data["options"] = {}
	(_data["options"] as Dictionary)[key] = value
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_data))


## Whole-number settings (e.g. the last versus level picked in the menu).
static func number(key: String, default: int) -> int:
	_load()
	return int((_data.get("options", {}) as Dictionary).get(key, default))


static func set_number(key: String, value: int) -> void:
	_load()
	if not _data.has("options"):
		_data["options"] = {}
	(_data["options"] as Dictionary)[key] = value
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_data))


static func format_ms(ms: int) -> String:
	if ms <= 0:
		return "--'--\"---"
	return "%d'%02d\"%03d" % [ms / 60000, (ms / 1000) % 60, ms % 1000]


## Player action "clear records": drops times, drift scores and checkpoint times but keeps options
## (music, language, view). Ghost files are removed by the caller (GhostRun.wipe).
static func clear_records() -> void:
	_load()
	for k: String in ["best", "drift", "splits", "elapsed"]:
		_data.erase(k)
	(_data.get("options", {}) as Dictionary).erase("rally_best_m")
	var options: Dictionary = _data.get("options", {})
	for key: String in options.keys():
		if key.begins_with("daily_rally_"):
			options.erase(key)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_data))


## Test helper: forget everything in memory and on disk for the current PATH.
static func wipe() -> void:
	_data = {}
	_loaded = true
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
