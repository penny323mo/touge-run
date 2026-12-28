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
	if not candidate.get(group) is Dictionary:
		candidate[group] = {}
	candidate[group][key] = value


static func replay_slot(track_id: String, car_id: String) -> int:
	_load()
	return int(_data.get("replays", {}).get(track_id + "|" + car_id, 0)) & 1


static func corners(track_id: String, car_id: String) -> Dictionary:
	_load()
	return _data.get("corners", {}).get(track_id + "|" + car_id, {})


## Independent from lap time: a slower, cleaner run may be a new streak.
static func best_link(track_id: String, car_id: String) -> int:
	_load()
	var group: Variant = _data.get("links")
	if not group is Dictionary:
		return 0
	var value: Variant = group.get(track_id + "|" + car_id)
	if not (value is int or value is float) or value < 1 or value != int(value):
		return 0
	return int(value)


## Both streaks belong to one traffic/car/direction record. A close
## streak is always part of a clean streak. Old saves have no entry.
static func best_passes(track_id: String, car_id: String) -> Vector2i:
	_load()
	var group: Variant = _data.get("passes")
	if not group is Dictionary or not track_id.ends_with("-TRF"):
		return Vector2i.ZERO
	var entry: Variant = group.get(track_id + "|" + car_id)
	if not entry is Dictionary:
		return Vector2i.ZERO
	for k: String in ["clean", "close"]:
		var n: Variant = entry.get(k)
		if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n > 2147483647 or n != int(n):
			return Vector2i.ZERO
	if entry.close > entry.clean:
		return Vector2i.ZERO
	return Vector2i(int(entry.clean), int(entry.close))


## Prepare an inactive replay first. The atomic JSON rename publishes the slot, time,
## splits and corner samples together. Old saves use the original filename (slot 0).
static func save_result(track_id: String, car_id: String, ms: int, points: int, splits: Array = [], elapsed_ms: int = 0, replay: GhostRun = null, samples: Dictionary = {}, links: int = 0, passes := Vector2i.ZERO) -> Dictionary:
	var prev := best_ms(track_id, car_id)
	var faster := ms > 0 and (prev <= 0 or ms < prev)
	var higher := points > best_drift(track_id, car_id)
	var linked := ms > 0 and links > best_link(track_id, car_id)
	var result := {"ok": true, "time": false, "drift": false, "link": false}
	var previous := Vector2i.ZERO
	var update_passes := false
	if ms > 0 and track_id.ends_with("-TRF") and passes.x > 0 and passes.y >= 0 and passes.y <= passes.x:
		previous = best_passes(track_id, car_id)
		update_passes = passes.x > previous.x or passes.y > previous.y
	if not faster and not higher and not linked and not update_passes:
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
	if linked:
		_put(next, "links", key, links)
	if update_passes:
		_put(next, "passes", key, {"clean": maxi(previous.x, passes.x), "close": maxi(previous.y, passes.y)})
	result.ok = _commit(next)
	if faster and replay != null:
		GhostRun.remove_slot(track_id, car_id, slot if result.ok else 1 - slot)
	result.time = faster and result.ok
	result.drift = higher and result.ok
	result.link = linked and result.ok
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


## Both settings screens reset a remembered downgrade when Auto is reselected.
static func set_quality_low(low: bool) -> bool:
	var values := {"quality_low": low}
	if not low:
		values[QualityLadder.AUTO_KEY] = 0
	return set_options(values)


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


## A prefix of successful rounds unlocks the next. Free times, ghosts and
## challenge progress never share keys. Old saves have no series dictionary.
static func series_times(key: String) -> Array:
	_load()
	var series: Variant = _data.get("series")
	if not series is Dictionary or not series.get(key) is Array:
		return []
	var times := []
	for time: Variant in series[key]:
		if times.size() == 3 or not (time is int or time is float) or int(time) <= 0:
			break
		times.append(int(time))
	return times


static func last_series(field: String, fallback: String) -> String:
	_load()
	var series: Variant = _data.get("series")
	return str(series.get(field, fallback)) if series is Dictionary else fallback


static func _weekly_key(key: String) -> bool:
	if not key.begins_with("week-"):
		return false
	var n := key.trim_prefix("week-")
	return n.is_valid_int() and str(int(n)) == n and int(n) >= 0 and int(n) < 100000


static func weekly_badges() -> int:
	_load()
	var groups: Variant = _data.get("series")
	if not groups is Dictionary:
		return 0
	var count := 0
	for key: String in groups:
		if _weekly_key(key) and series_times(key).size() == 3:
			count += 1
	return count


static func save_round(key: String, index: int, ms: int, car: String) -> bool:
	var times := series_times(key)
	if index < 0 or index >= 3 or index > times.size() or ms <= 0 or (key not in ["licence", "cup"] and not _weekly_key(key)):
		return false
	if index == times.size():
		times.append(ms)
	else:
		times[index] = mini(times[index], ms)
	var next := _data.duplicate(true)
	if not next.get("series") is Dictionary:
		next.series = {}
	next.series[key] = times
	next.series.last = key
	next.series[key + "_car"] = car
	next.series[key + "_next"] = (index + 1) % 3
	return _commit(next)


## Player action "clear records": drops times, drift scores and checkpoint times but keeps options
## (music, language, view). Ghost files are removed by the caller (GhostRun.wipe).
static func clear_records() -> bool:
	_load()
	var next := _data.duplicate(true)
	for k: String in ["best", "drift", "splits", "elapsed", "corners", "replays", "links", "passes", "series"]:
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
