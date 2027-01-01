class_name GameConfig
extends RefCounted
## Current selection, shared between the menu scene and the game scene.

static var track_id: String = "TRK-01"
static var start_pressed_ms: int = 0   ## when START was pressed (load-time log)
static var car_id: String = "gt"
static var reverse: bool = false   ## drive the selected track finish -> start
static var versus: int = 0         ## 0 = time attack alone; 1..3 = race a computer-driven car (easy / normal / hard)

## The URL selection (?track= / ?car= / ?dir=) is applied once per page load; after that the menu and
## the in-game buttons decide. Without this, "MENU" or "NEXT COURSE" from a deep link snapped back to
## the URL's course.
static var traffic: bool = false     ## time attack through ordinary traffic (own records; not combined with versus)
static var rally: bool = false       ## endless rally stage (random road, checkpoint clock); the selected course is not used
static var long_course: bool = false ## menu: the LONG version of the selected course, where it has one
static var drift: bool = false       ## drift attack: the course is scored on drift points against a time limit (own records)
static var rally_seed: int = 0        ## 0 = pick a new stage at the next start
static var daily_splits := PackedInt32Array()
static var daily_invalid := false
static var daily_date: String = ""
static var daily_target_m: int = -1   ## A friend's whole-metre result, or -1 for an ordinary daily run.


static func today_in_macau() -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) + 8 * 3600)


static func valid_daily_date(day: String) -> bool:
	var parts := day.split("-")
	if day.length() != 10 or parts.size() != 3 or not day.replace("-", "").is_valid_int():
		return false
	var year := int(parts[0])
	var month := int(parts[1])
	var dom := int(parts[2])
	if year < 2026 or year > 2099 or month < 1 or month > 12 or dom < 1:
		return false
	var limits := [31, 29 if year % 4 == 0 else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	return dom <= int(limits[month - 1]) and day == "%04d-%02d-%02d" % [year, month, dom]


static func start_daily(day: String, target: String = "", splits: String = "") -> void:
	set_mode_index(Rival.LEVELS.size() + 4)
	if not valid_daily_date(day):
		daily_invalid = true
		day = today_in_macau()
		target = ""
		splits = ""
	daily_date = day
	if target.length() > 0 and target.length() <= 9:
		var metres := target.to_int()
		if metres >= 0 and str(metres) == target:
			daily_target_m = metres
	if not target.is_empty() and daily_target_m < 0:
		daily_invalid = true
	if not splits.is_empty():
		daily_splits = RallyRules.parse_splits(splits, daily_target_m)
		daily_invalid = daily_splits.is_empty()
	rally_seed = int(day.replace("-", ""))
	car_id = ["gt", "tofu", "coupe"][rally_seed % 3]
	track_id = "TRK-01"
	online = false
	reverse = false
	long_course = false
	time_of_day = ""
	weather = ""
	query_applied = true
static var chase_lead: bool = false  ## chase battle the other way round: the player starts in front, the rival hunts
static var chase: bool = false       ## chase battle: the rival (CHASE_LEVEL) starts ahead; implies versus = CHASE_LEVEL
const LEAD_LEVEL := 2       ## NORMAL pace when it is the rival doing the hunting
const CHASE_LEVEL := 1      ## EASY pace: with a 50 m head start, NORMAL beat even a gold-medal lap
static var query_applied: bool = false
static var time_of_day: String = ""    ## TrackTheme.TIMES: "" = the course's own light
static var weather: String = ""        ## TrackTheme.WEATHERS: "" = clear
## Medal targets in traffic mode: the pace lap + 6 % (used by the race and the course list alike).
const TRAFFIC_PACE_FACTOR := 1.06

## Medal reference lap for a course run key in the current mode.
static func pace_ms(run_key: String) -> int:
	var pace := Medals.pace_ms(run_key)
	return int(pace * TRAFFIC_PACE_FACTOR) if traffic else pace

static var online: bool = false        ## two players in an online room (NetLink); the other car is the other player
static var online_nonce: int = 0       ## the race PLAYER 1 started (ignores stale messages from an earlier race)
static var menu_page: int = 0          ## front-end page to show when the menu scene loads (0 = title, shown once per page load)
static var versus_restored: bool = false   ## the saved versus level is read once per page load (menu)


## The course after `current` in the catalog, wrapping at the end.
static func next_track_id(current: String) -> String:
	var all := TrackCatalog.all()
	var cur := TrackCatalog.get_def(current)
	var base := String(cur.get("base", current))
	for i in all.size():
		if all[i]["id"] == base:
			# stay on the long versions when the player is driving one
			return TrackCatalog.variant(all[(i + 1) % all.size()]["id"], cur.has("base"))
	return all[0]["id"]


## Only the local results card cycles through the measured roads. Daily
## seeds and shared room choices still use the original catalogue.
static func next_local_track_id(current: String) -> String:
	for i in TrackCatalog.SPECIAL.size():
		if TrackCatalog.SPECIAL[i].id == current:
			return TrackCatalog.SPECIAL[(i + 1) % TrackCatalog.SPECIAL.size()].id
	return next_track_id(current)


## Index of a random course other than `current` out of `count`; `roll` is any non-negative integer.
static func random_other_index(count: int, current: int, roll: int) -> int:
	if count <= 1:
		return 0
	return (current + 1 + roll % (count - 1)) % count


## The menu's mode button steps through: time attack, versus easy / normal / hard, traffic, chase (player hunts), lead (player is hunted), endless rally, drift attack.
static func mode_index() -> int:
	if drift:
		return Rival.LEVELS.size() + 5
	if rally:
		return Rival.LEVELS.size() + 4
	if chase:
		return Rival.LEVELS.size() + (3 if chase_lead else 2)
	return Rival.LEVELS.size() + 1 if traffic else versus


static func clear_daily() -> void:
	daily_date = ""
	daily_target_m = -1
	daily_splits.clear()
	daily_invalid = false


static func set_mode_index(i: int) -> void:
	clear_daily()
	var n := Rival.LEVELS.size() + 6
	i = posmod(i, n)
	drift = i == n - 1
	rally = i == n - 2
	chase_lead = i == n - 3
	chase = i == n - 3 or i == n - 4
	traffic = i == n - 5
	versus = (LEAD_LEVEL if chase_lead else CHASE_LEVEL) if chase else (0 if traffic or rally or drift else i)


## Records key for the current mode: traffic runs keep their own best times.
static func mode_key(run_key: String) -> String:
	return run_key + "-DRF" if drift else (run_key + "-TRF" if traffic else run_key)
