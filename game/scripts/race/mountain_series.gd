class_name MountainSeries
extends RefCounted
## Each set has its own ordered, persistent record. Leaving a run restores the
## previous free-race selection. No changes to the player's handling assists.

const SETS := [
	{"id": "licence", "name": "MOUNTAIN LICENCE", "badge": "PASS HOLDER", "rounds": [
		{"track": "TRK-01", "reverse": false, "goal": "clean"},
		{"track": "TRK-03", "reverse": true, "goal": "limit", "limit": 130},
		{"track": "TRK-06", "reverse": false, "goal": "time", "seconds": 85},
	]},
	{"id": "cup", "name": "SUMMIT CUP", "badge": "SUMMIT CHAMPION", "rounds": [
		{"track": "TRK-05", "reverse": true, "goal": "time", "seconds": 95},
		{"track": "TRK-07", "reverse": false, "goal": "clean"},
		{"track": "TRK-02", "reverse": false, "goal": "lead"},
	]},
	{"id": "weekly", "name": "WEEKLY RUN", "badge": "WEEKLY WINNER"},
]
const ROUNDS := 3
const WEEKLY := 2
# Disjoint pools avoid repeat courses or snow replacing scheduled rain.
const LINK_ROADS := ["TRK-08", "TRK-05", "TRK-02", "TRK-01"]
const WET_ROADS := ["TRK-07", "TRK-04", "TRK-13"]
const LEAD_ROADS := ["TRK-03", "TRK-12", "TRK-06", "TRK-14"]
const WEEK_S := 7 * 86400
const FIRST_MONDAY := 4 * 86400
static var current: MountainSeries
static var returning := -1

var group: int
var week := -1
var schedule: Dictionary
var best_link := 0
var good_exits := 0
var index: int
var rule: Dictionary
var previous: Dictionary
var peak := 0
var hits := 0
var passed_by := false


## Use the same Macau calendar as Daily Rally. The number identifies the
## Monday, even across New Year. A started series keeps its original schedule.
static func week_number(day: String = "") -> int:
	var date := day if not day.is_empty() else GameConfig.today_in_macau()
	var stamp := Time.get_unix_time_from_datetime_string(date + "T00:00:00")
	return floori((stamp - FIRST_MONDAY) / float(WEEK_S))


static func record_key(which: int, week_id: int = -1) -> String:
	if which != WEEKLY:
		return SETS[which].id
	if week_id < 0:
		week_id = current.week if current != null and current.group == WEEKLY else week_number()
	return "week-%d" % week_id


static func lineup(which: int, week_id: int) -> Dictionary:
	if which != WEEKLY:
		return SETS[which]
	var card: Dictionary = SETS[WEEKLY].duplicate()
	card.id = record_key(which, week_id)
	card.monday = Time.get_date_string_from_unix_time(FIRST_MONDAY + week_id * WEEK_S)
	card.rounds = [
		{"track": LINK_ROADS[week_id % LINK_ROADS.size()], "reverse": (week_id / LINK_ROADS.size()) % 2 == 1,
			"goal": "link", "target": 2, "time": "day"},
		{"track": WET_ROADS[week_id % WET_ROADS.size()], "reverse": week_id % 2 == 0,
			"goal": "wet", "target": 3, "time": "night" if week_id % 2 else "dusk", "weather": "rain"},
		{"track": LEAD_ROADS[(week_id + week_id / 5) % LEAD_ROADS.size()], "reverse": (week_id / 3) % 2 == 0,
			"goal": "lead", "time": "dusk"},
	]
	return card


static func progress(which: int, week_id: int = -1) -> Array:
	return SaveService.series_times(record_key(which, week_id))


static func resume_index(which: int, week_id: int = -1) -> int:
	var count := progress(which, week_id).size()
	if count < ROUNDS:
		return count
	# Replaying a completed set keeps the badge and best times while resuming
	# after the last successful stage of the new attempt.
	return clampi(SaveService.last_series(record_key(which, week_id) + "_next", "0").to_int(), 0, ROUNDS - 1)


static func description(stage: Dictionary) -> String:
	match stage.goal:
		"link": return Loc.t("Link %d corners") % stage.target
		"wet": return Loc.t("Rain  /  %d clean exits") % stage.target
		"clean": return Loc.t("No wall hits or resets")
		"limit": return Loc.t("Stay at or below %d km/h") % stage.limit
		"time": return Loc.t("Finish within %d s") % stage.seconds
		_: return Loc.t("Stay ahead to the finish")


static func begin(which: int, car_id: String, week_id: int = -1) -> void:
	if current != null:
		return
	current = MountainSeries.new()
	current.previous = {"car": GameConfig.car_id, "track": GameConfig.track_id, "mode": GameConfig.mode_index(),
		"reverse": GameConfig.reverse, "long": GameConfig.long_course, "time": GameConfig.time_of_day,
		"weather": GameConfig.weather, "online": GameConfig.online}
	current.group = which
	current.week = week_number() if week_id < 0 else week_id
	current.schedule = lineup(which, current.week)
	GameConfig.car_id = car_id
	current.prepare(resume_index(which, current.week))


func prepare(round_index: int) -> void:
	index = round_index
	rule = schedule.rounds[index]
	GameConfig.set_mode_index(Rival.LEVELS.size() + 3 if rule.goal == "lead" else 0)
	GameConfig.online = false
	GameConfig.track_id = rule.track
	GameConfig.reverse = rule.reverse
	GameConfig.long_course = false
	GameConfig.time_of_day = rule.get("time", "")
	GameConfig.weather = rule.get("weather", "")
	GameConfig.query_applied = true
	reset()


static func leave() -> void:
	if current == null:
		return
	returning = current.group
	var old := current.previous
	GameConfig.set_mode_index(old.mode)
	GameConfig.track_id = old.track
	GameConfig.car_id = old.car
	GameConfig.reverse = old.reverse
	GameConfig.long_course = old.long
	GameConfig.time_of_day = old.time
	GameConfig.weather = old.weather
	GameConfig.online = old.online
	current = null


func reset() -> void:
	best_link = 0
	good_exits = 0
	hits = 0
	peak = 0
	passed_by = false


func observe(speed_kmh: float, passes: int, linked: int = 0, exits: int = 0) -> void:
	best_link = maxi(best_link, linked)
	good_exits = maxi(good_exits, exits)
	# Match the displayed tachometer, including its whole-km/h rounding.
	peak = maxi(peak, roundi(speed_kmh))
	passed_by = passed_by or passes > 0


func target_reached() -> bool:
	return (rule.goal == "link" and best_link >= rule.target) or (rule.goal == "wet" and good_exits >= rule.target)


func objective() -> String:
	if rule.goal == "link":
		if target_reached():
			return Loc.t("LINK x%d  /  DONE") % best_link
		return Loc.t("BEST LINK  %d / %d") % [best_link, rule.target]
	if rule.goal == "wet":
		if target_reached():
			return Loc.t("%d EXITS  /  DONE") % good_exits
		return Loc.t("CLEAN EXITS  %d / %d") % [good_exits, rule.target]
	return description(rule)


func failure(ms: int, resets: int) -> String:
	match rule.goal:
		"clean":
			if hits > 0: return Loc.t("WALL HITS  %d") % hits
			if resets > 0: return Loc.t("RESET USED")
		"limit":
			if peak > int(rule.limit): return Loc.t("TOP SPEED  %d km/h") % peak
		"time":
			if ms > int(rule.seconds) * 1000: return Loc.t("OVER BY %.3f s") % ((ms - int(rule.seconds) * 1000) / 1000.0)
		"lead":
			if passed_by: return Loc.t("OVERTAKEN")
	return ""


func finish(ms: int, resets: int, valid: bool, won: bool) -> Dictionary:
	var reason := failure(ms, resets) if valid and ms > 0 else Loc.t("UNRANKED RUN")
	if reason.is_empty() and rule.has("target") and not target_reached():
		reason = objective()
	if reason.is_empty() and rule.goal == "lead" and not won:
		reason = Loc.t("RIVAL FINISHED FIRST")
	return {"group": group, "round": index + 1, "passed": reason.is_empty(), "reason": reason,
		"goal": description(rule), "final_ms": ms, "best_ms": best_ms(), "awarded": false}


func best_ms() -> int:
	var times := progress(group, week)
	return int(times[index]) if index < times.size() else 0


func store(result: Dictionary) -> bool:
	if not result.passed:
		return true
	var first := progress(group, week).size() == ROUNDS - 1 and index == ROUNDS - 1
	if not SaveService.save_round(record_key(group, week), index, result.final_ms, GameConfig.car_id):
		return false
	var times := progress(group, week)
	result.best_ms = times[index]
	if index == ROUNDS - 1:
		result.stage_bests = times
		result.roads = []
		for stage: Dictionary in schedule.rounds:
			result.roads.append(stage.track)
	result.awarded = first
	return true
