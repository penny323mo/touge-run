class_name NetRoom
extends RefCounted
## Two-player room rules (pure logic; NetLink moves the messages). No accounts: each visit is a random id.
##
## Roles: whoever is in the room first is PLAYER 1. A newcomer listens for CLAIM_S before taking a
## seat: if it hears PLAYER 1 it becomes PLAYER 2, if both seats are heard the room is FULL. Two players
## who arrive at the same moment both claim seat 1; the lower id keeps it, the other moves to 2.
## No clocks are compared, so phones with wrong time settings cannot swap the roles.
##
## Messages (JSON): {"t": "h", id, seat, car, paint, track, dir, long}  hello, every HELLO_S
##                  (hello also carries time, weather, ready, race)
##                  {"t": "start", id, track, dir, long, time, weather, n}  PLAYER 1 starts the race (n = race nonce)
##                  {"t": "ld", id, n}  this player's course is built and warmed up
##                  {"t": "go", id, n}  PLAYER 1: both loaded, countdown now
##                  {"t": "st", id, n, p: [x, y, z], h, v, s}  car state (~10 Hz)
##                  {"t": "fin", id, n, ms}  took the flag
##                  {"t": "bye", id}  left

const HELLO_S := 1.0
const CLAIM_S := 1.6      ## listening time before taking a seat
const SILENT_S := 2.5
const LOST_S := 15.0       ## no message for this long: the other player has gone

enum Seat { NONE = 0, ONE = 1, TWO = 2, FULL = 3 }

var id: String = ""
var seat: int = Seat.NONE
var car: String = "gt"
var paint: int = 0
var track: String = ""          ## PLAYER 1's choice is the race's course
var dir: String = ""
var long: bool = false
var time_of_day: String = ""    ## PLAYER 1's shared settings: "" (course default) / day / dusk / night
var weather: String = ""        ## "" (clear) / rain
var ready: bool = false         ## PLAYER 2 has pressed READY (PLAYER 1 is ready by starting)
var ready_sig: String = ""      ## the course and settings PLAYER 2 said READY to (review 2026-11-18)
var racing: bool = false        ## shown to the room list: this room is in a race
var peer: Dictionary = {}       ## the other player: {id, seat, car, paint, track, dir, long, last}
# Match state lives in the link across scene loads. One nonce identifies one heat.
var heat := 0
var lead := Seat.ONE
var cup := false
var wins := [0, 0]
var finish_ms := 0
var rival_ms := 0
var choice := ""
var peer_choice := ""
var transition := {}
var _last_peer := ""
var outbox: Array[String] = []
var events: Array[Dictionary] = []   ## for the game: {"t": "start"|"go"|"st"|"fin"|"left", ...}
var clock: float = 0.0
var latency: float = 0.1             ## one-way message delay to the other player, s (half the measured round trip)
var _ping_t: float = 0.0
const PING_S := 2.0
var _joined_at: float = 0.0
var _hello_t: float = 0.0
var _seen_seats: Dictionary = {}     ## seat -> id heard while listening


static func new_id(rng_seed: int = 0) -> String:
	var rng := RandomNumberGenerator.new()
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	return "%08x" % (rng.randi() & 0x7fffffff)


func _init(my_id: String = "") -> void:
	id = my_id if my_id != "" else NetRoom.new_id()


func join() -> void:
	seat = Seat.NONE
	peer = {}
	_seen_seats = {}
	_joined_at = clock
	_hello_t = 0.0
	_send_hello()


func has_peer() -> bool:
	return not peer.is_empty() and clock - float(peer.get("last", -999.0)) < LOST_S


func full() -> bool:
	return seat == Seat.ONE and has_peer() or seat == Seat.TWO and has_peer()


## Advance time and handle received messages.
func step(dt: float, inbox: Array) -> void:
	clock += dt
	# Expire before reading buffered traffic on wake. Old frames cannot revive a race.
	if not peer.is_empty() and not has_peer():
		_drop_peer(true)
	for raw: Variant in inbox:
		var m: Variant = JSON.parse_string(str(raw)) if raw is String else raw
		if m is Dictionary:
			_receive(m)
	if seat == Seat.NONE and clock - _joined_at >= CLAIM_S:
		if _seen_seats.has(1) and _seen_seats.has(2):
			seat = Seat.FULL
		elif _seen_seats.has(1):
			seat = Seat.TWO
		else:
			seat = Seat.ONE
		_send_hello()
	if seat != Seat.FULL and clock - _hello_t >= HELLO_S:
		_send_hello()
	if has_peer() and clock - _ping_t >= PING_S:
		_ping_t = clock
		send({"t": "pg", "c": snappedf(clock, 0.001)})


func send(m: Dictionary) -> void:
	m["id"] = id
	outbox.append(JSON.stringify(m))


func bye_message() -> String:
	return JSON.stringify({"t": "bye", "id": id})


func _send_hello() -> void:
	_hello_t = clock
	send({"t": "h", "seat": seat, "car": car, "paint": paint, "track": track, "dir": dir, "long": long,
		"time": time_of_day, "weather": weather, "ready": ready, "ready_sig": ready_sig if ready else "", "race": racing,
		"heat": heat, "choice": choice, "ms": finish_ms, "transition": transition})


## The race settings PLAYER 1 offers, as one comparable string.
static func settings_sig(track_v: String, dir_v: String, long_v: bool, time_v: String, weather_v: String) -> String:
	return "%s|%s|%s|%s|%s" % [track_v, dir_v, long_v, time_v, weather_v]


## The settings this player is offering (PLAYER 1) or was offered by PLAYER 1 (PLAYER 2).
func offered_sig() -> String:
	if seat == Seat.TWO:
		return settings_sig(String(peer.get("track", "")), String(peer.get("dir", "")), bool(peer.get("long", false)), String(peer.get("time", "")), String(peer.get("weather", "")))
	return settings_sig(track, dir, long, time_of_day, weather)


## PLAYER 1: the other player said READY to exactly what is offered now.
func peer_ready_for_current() -> bool:
	return has_peer() and bool(peer.get("ready", false)) and String(peer.get("ready_sig", "")) == offered_sig()


## Say something changed now instead of at the next hello (settings, READY).
func announce() -> void:
	if seat != Seat.NONE and seat != Seat.FULL:
		_send_hello()


func _receive(m: Dictionary) -> void:
	var from := String(m.get("id", ""))
	if from == "" or from == id:
		return
	var t := String(m.get("t", ""))
	if t == "bye":
		if peer.get("id", "") == from:
			_drop_peer(false)
		return
	var their_seat := int(m.get("seat", -1)) if t == "h" else -1
	# A third visitor must not change either occupied seat, even during a dropout.
	if racing and from != _last_peer:
		return
	if seat in [Seat.ONE, Seat.TWO] and has_peer() and peer["id"] != from:
		return
	if t == "h" and their_seat in [1, 2]:
		if seat == Seat.NONE and m.get("race", false):
			_seen_seats = {1: from, 2: from}
		_seen_seats[their_seat] = from
		if racing and their_seat == seat:
			return
		# both claimed seat 1 (arrived together): the lower id keeps it
		if seat == Seat.ONE and their_seat == 1 and from < id:
			seat = Seat.TWO
			_send_hello()
		elif seat == Seat.TWO and their_seat == 2 and from < id:
			seat = Seat.ONE if not _seen_seats.has(1) or _seen_seats[1] == id else Seat.FULL
	# a third visitor is not our peer; the peer is the one in the other seat (or the first heard)
	if seat == Seat.FULL or (t == "h" and their_seat not in [1, 2]):
		return
	if peer.is_empty() and t != "h":
		return
	if not peer.is_empty() and peer["id"] != from:
		if clock - float(peer["last"]) < LOST_S:
			return                                # someone else's message: ignore
	if peer.is_empty() or peer["id"] != from:
		peer = {"id": from}
	peer["last"] = clock
	if t == "h":
		for k: String in ["seat", "car", "paint", "track", "dir", "long", "time", "weather", "ready", "ready_sig", "race"]:
			peer[k] = m.get(k, peer.get(k))
		if racing and heat > 0:
			_read_match(m)
		if peer.get("seat", 0) == seat and seat != Seat.NONE and from > id:
			peer["seat"] = 3 - seat              # they will move seats on hearing us
	elif t == "pg":
		send({"t": "po", "c": m.get("c", 0.0), "to": from})
	elif t == "po":
		if String(m.get("to", "")) == id:
			var rtt := clampf(clock - float(m.get("c", clock)), 0.0, 2.0)
			latency = lerpf(latency, rtt * 0.5, 0.3)
	elif t in ["start", "ld", "go", "st", "fin"]:
		if t == "fin" and racing and int(m.get("n", 0)) == heat:
			_confirm_time(m)
			return
		var e := m.duplicate()
		events.append(e)


## Seat the other player has, as the game should show it (1 or 2; 0 = unknown yet).
func peer_seat() -> int:
	if not has_peer():
		return 0
	return 3 - seat if seat in [Seat.ONE, Seat.TWO] else int(peer.get("seat", 0))


func _drop_peer(expired: bool) -> void:
	peer = {}
	_last_peer = ""
	ready = false
	events.append({"t": "left", "expired": expired})


func remaining() -> int:
	if not has_peer():
		return 0
	var silence := clock - float(peer.last)
	return ceili(LOST_S - silence) if silence >= SILENT_S else 0


func begin(n: int) -> void:
	_last_peer = str(peer.get("id", ""))
	ready = false
	racing = true
	heat = n
	finish_ms = 0
	rival_ms = 0
	choice = ""
	peer_choice = ""
	transition = {}
	announce()


func grid_s(player: int) -> float:
	return 22.0 if player == lead else 19.0


func _confirm_time(m: Dictionary) -> void:
	var ms: Variant = m.get("ms", 0)
	if rival_ms == 0 and (ms is int or ms is float) and ms > 0 and ms <= 86400000 and int(ms) == ms:
		rival_ms = int(ms)
		events.append({"t": "fin", "n": heat, "ms": rival_ms})


func _read_match(m: Dictionary) -> void:
	if m.get("heat") == heat:
		_confirm_time(m)
		peer_choice = str(m.get("choice", ""))
		if seat == Seat.TWO and peer_choice != choice:
			choice = ""
	elif seat == Seat.TWO and m.get("transition") is Dictionary:
		var next: Dictionary = m.transition
		if next.get("from") == heat and next.get("action") == choice and not choice.is_empty() and next.get("to") == m.get("heat"):
			if next.to is int or next.to is float:
				events.append({"t": "advance", "n": int(next.to)})


## Project the current score from immutable finish times. Only advance() commits
## it, once per heat. A draw replays the round without awarding a point.
func score() -> Array:
	var points := wins.duplicate()
	if cup and finish_ms > 0 and rival_ms > 0 and finish_ms != rival_ms:
		var winner := seat if finish_ms < rival_ms else 3 - seat
		points[winner - 1] += 1
	return points


func continuing() -> bool:
	return cup and not score().has(2)


func can_choose(action: String) -> bool:
	if not racing or not has_peer() or remaining() > 0 or finish_ms <= 0 or rival_ms <= 0:
		return false
	if seat == Seat.TWO and action != peer_choice:
		return false
	return action == "round" if continuing() else action in ["swap", "next", "cup"]


func choose(action: String) -> void:
	if can_choose(action):
		choice = action
		announce()


func agreed() -> bool:
	return not choice.is_empty() and choice == peer_choice and can_choose(choice)


func advance(n: int) -> bool:
	if not agreed() or n <= 0 or n == heat or n > (1 << 30):
		return false
	var previous := {"from": heat, "to": n, "action": choice}
	wins = score() if continuing() else [0, 0]
	cup = choice in ["cup", "round"]
	lead = 3 - lead
	begin(n)
	if seat == Seat.ONE:
		# Repeat the decision until the guest has crossed the scene boundary.
		transition = previous
		announce()
	return true
