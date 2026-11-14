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
