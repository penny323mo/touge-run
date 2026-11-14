class_name GameConfig
extends RefCounted
## Current selection, shared between the menu scene and the game scene.

static var track_id: String = "TRK-01"
static var car_id: String = "gt"
static var reverse: bool = false   ## drive the selected track finish -> start
static var versus: int = 0         ## 0 = time attack alone; 1..3 = race a computer-driven car (easy / normal / hard)

## The URL selection (?track= / ?car= / ?dir=) is applied once per page load; after that the menu and
## the in-game buttons decide. Without this, "MENU" or "NEXT COURSE" from a deep link snapped back to
## the URL's course.
static var traffic: bool = false     ## time attack through ordinary traffic (own records; not combined with versus)
static var chase_lead: bool = false  ## chase battle the other way round: the player starts in front, the rival hunts
static var chase: bool = false       ## chase battle: the rival (CHASE_LEVEL) starts ahead; implies versus = CHASE_LEVEL
const LEAD_LEVEL := 2       ## NORMAL pace when it is the rival doing the hunting
const CHASE_LEVEL := 1      ## EASY pace: with a 50 m head start, NORMAL beat even a gold-medal lap
static var query_applied: bool = false
static var versus_restored: bool = false   ## the saved versus level is read once per page load (menu)


## The course after `current` in the catalog, wrapping at the end.
static func next_track_id(current: String) -> String:
	var all := TrackCatalog.all()
	for i in all.size():
		if all[i]["id"] == current:
			return all[(i + 1) % all.size()]["id"]
	return all[0]["id"]


## Index of a random course other than `current` out of `count`; `roll` is any non-negative integer.
static func random_other_index(count: int, current: int, roll: int) -> int:
	if count <= 1:
		return 0
	return (current + 1 + roll % (count - 1)) % count


## The menu's mode button steps through: time attack, versus easy / normal / hard, traffic, chase (player hunts), lead (player is hunted).
static func mode_index() -> int:
	if chase:
		return Rival.LEVELS.size() + (3 if chase_lead else 2)
	return Rival.LEVELS.size() + 1 if traffic else versus


static func set_mode_index(i: int) -> void:
	var n := Rival.LEVELS.size() + 4
	i = posmod(i, n)
	chase_lead = i == n - 1
	chase = i >= n - 2
	traffic = i == n - 3
	versus = (LEAD_LEVEL if chase_lead else CHASE_LEVEL) if chase else (0 if traffic else i)


## Records key for the current mode: traffic runs keep their own best times.
static func mode_key(run_key: String) -> String:
	return run_key + "-TRF" if traffic else run_key
