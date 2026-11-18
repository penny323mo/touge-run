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
const LOST_S := 5.0       ## no message for this long: the other player has gone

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
	if not peer.is_empty() and clock - float(peer["last"]) >= LOST_S:
		peer = {}
		events.append({"t": "left"})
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
		"time": time_of_day, "weather": weather, "ready": ready, "ready_sig": ready_sig if ready else "", "race": racing})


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
			peer = {}
			events.append({"t": "left"})
		return
	var their_seat := int(m.get("seat", -1)) if t == "h" else -1
	if t == "h" and their_seat in [1, 2]:
		_seen_seats[their_seat] = from
		# both claimed seat 1 (arrived together): the lower id keeps it
		if seat == Seat.ONE and their_seat == 1 and from < id:
			seat = Seat.TWO
			_send_hello()
		elif seat == Seat.TWO and their_seat == 2 and from < id:
			seat = Seat.ONE if not _seen_seats.has(1) or _seen_seats[1] == id else Seat.FULL
	# a third visitor is not our peer; the peer is the one in the other seat (or the first heard)
	if seat == Seat.FULL:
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
		if peer.get("seat", 0) == seat and seat != Seat.NONE and from > id:
			peer["seat"] = 3 - seat              # they will move seats on hearing us
	elif t == "pg":
		send({"t": "po", "c": m.get("c", 0.0), "to": from})
	elif t == "po":
		if String(m.get("to", "")) == id:
			var rtt := clampf(clock - float(m.get("c", clock)), 0.0, 2.0)
			latency = lerpf(latency, rtt * 0.5, 0.3)
	elif t in ["start", "ld", "go", "st", "fin"]:
		var e := m.duplicate()
		events.append(e)


## Seat the other player has, as the game should show it (1 or 2; 0 = unknown yet).
func peer_seat() -> int:
	if not has_peer():
		return 0
	return 3 - seat if seat in [Seat.ONE, Seat.TWO] else int(peer.get("seat", 0))
