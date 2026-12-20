class_name NetSlots
extends RefCounted
## The room list: what each of the SLOTS room channels looks like from the outside, read from the
## hellos of whoever is inside (pure logic; NetLink feeds it).

const SLOTS := 3
const LOST_S := NetRoom.LOST_S

enum State { EMPTY, WAITING, FULL, RACING }

var clock: float = 0.0
var _seen: Array[Dictionary] = []     ## per slot: seat (1/2) -> {last, car, track, race}


func _init() -> void:
	for i in SLOTS:
		_seen.append({})


func step(dt: float) -> void:
	clock += dt


func heard(slot: int, raw: Variant) -> void:
	var m: Variant = JSON.parse_string(str(raw)) if raw is String else raw
	if not (m is Dictionary) or slot < 0 or slot >= SLOTS:
		return
	if m.get("t", "") == "bye":
		for s: int in (_seen[slot] as Dictionary).keys():
			if _seen[slot][s].get("id", "") == m.get("id", ""):
				# In a race both links close when either player leaves. The
				# departing client can miss the other BYE while resubscribing.
				if _seen[slot][s].race:
					_seen[slot].clear()
					return
				_seen[slot].erase(s)
		return
	var seat := int(m.get("seat", 0))
	if m.get("t", "") != "h" or not seat in [1, 2]:
		return
	_seen[slot][seat] = {"last": clock, "id": m.get("id", ""), "car": m.get("car", ""), "track": m.get("track", ""), "race": bool(m.get("race", false))}


func _alive(slot: int) -> Array:
	var out: Array = []
	for s: int in (_seen[slot] as Dictionary).keys():
		if clock - float(_seen[slot][s]["last"]) < LOST_S:
			out.append(s)
	return out


func state(slot: int) -> int:
	var seats := _alive(slot)
	if seats.is_empty():
		return State.EMPTY
	for s: int in seats:
		if _seen[slot][s]["race"]:
			return State.RACING
	return State.FULL if seats.size() >= 2 else State.WAITING


## PLAYER 1's course in that room ("" when empty).
func track(slot: int) -> String:
	if 1 in _alive(slot):
		return String(_seen[slot][1]["track"])
	return ""


func players(slot: int) -> int:
	return _alive(slot).size()
