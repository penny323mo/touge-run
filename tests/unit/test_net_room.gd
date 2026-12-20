extends TestCase
## Two-player room rules over a simulated message bus (no browser, no network).


## Delivers every room's outbox to all the others, then steps them.
func _run(rooms: Array, seconds: float, dt: float = 0.1) -> void:
	var t := 0.0
	while t < seconds:
		var mail: Array = []
		for r: NetRoom in rooms:
			mail.append(r.outbox.duplicate())
			r.outbox.clear()
		for i in rooms.size():
			var inbox: Array = []
			for j in rooms.size():
				if j != i:
					inbox.append_array(mail[j])
			(rooms[i] as NetRoom).step(dt, inbox)
		t += dt


func test_first_in_is_player_one_and_the_next_is_player_two() -> void:
	var a := NetRoom.new("aaaa0001")
	var b := NetRoom.new("bbbb0002")
	a.join()
	_run([a], 2.0)
	check(a.seat == NetRoom.Seat.ONE, "alone in the room: player 1 (got %d)" % a.seat)
	b.join()
	_run([a, b], 3.0)
	check(b.seat == NetRoom.Seat.TWO, "second in: player 2 (got %d)" % b.seat)
	check(a.has_peer() and b.has_peer(), "both see each other")
	check(a.peer_seat() == 2 and b.peer_seat() == 1, "each knows the other's seat")


func test_role_does_not_depend_on_ids_when_arriving_one_after_the_other() -> void:
	var a := NetRoom.new("ffff0009")       # high id, but first in
	var b := NetRoom.new("0000aaaa")
	a.join()
	_run([a], 2.0)
	b.join()
	_run([a, b], 3.0)
	check(a.seat == NetRoom.Seat.ONE and b.seat == NetRoom.Seat.TWO, "first in keeps seat 1 (a %d, b %d)" % [a.seat, b.seat])


func test_simultaneous_arrival_settles_on_one_and_two() -> void:
	var a := NetRoom.new("bbbb0002")
	var b := NetRoom.new("aaaa0001")
	a.join()
	b.join()
	_run([a, b], 4.0)
	var seats := [a.seat, b.seat]
	seats.sort()
	check(seats == [1, 2], "one player 1 and one player 2 (got %s)" % str(seats))


func test_third_visitor_finds_the_room_full_and_does_not_disturb_it() -> void:
	var a := NetRoom.new("aaaa0001")
	var b := NetRoom.new("bbbb0002")
	var c := NetRoom.new("cccc0003")
	a.join()
	_run([a], 2.0)
	b.join()
	_run([a, b], 3.0)
	c.join()
	_run([a, b, c], 3.0)
	check(c.seat == NetRoom.Seat.FULL, "third visitor: room full (got %d)" % c.seat)
	check(a.seat == 1 and b.seat == 2 and a.peer["id"] == b.id and b.peer["id"] == a.id, "the two players keep their seats and each other")


func test_leaving_frees_the_seat_and_is_reported() -> void:
	var a := NetRoom.new("aaaa0001")
	var b := NetRoom.new("bbbb0002")
	a.join()
	_run([a], 2.0)
	b.join()
	_run([a, b], 3.0)
	a.events.clear()
	_run([a], NetRoom.LOST_S + 0.5)       # b stops talking
	check(not a.has_peer(), "silent player dropped after %.0f s" % NetRoom.LOST_S)
	var left := false
	for e: Dictionary in a.events:
		left = left or e["t"] == "left"
	check(left, "the game is told the other player left")
	var c := NetRoom.new("cccc0003")
	c.join()
	_run([a, c], 3.0)
	check(a.seat == 1 and c.seat == 2, "a newcomer takes the free seat 2 (got %d)" % c.seat)


func test_race_messages_reach_the_other_player() -> void:
	var a := NetRoom.new("aaaa0001")
	var b := NetRoom.new("bbbb0002")
	a.track = "TRK-08"
	a.join()
	_run([a], 2.0)
	b.join()
	_run([a, b], 3.0)
	check(b.peer.get("track", "") == "TRK-08", "player 2 sees player 1's course")
	b.events.clear()
	a.send({"t": "start", "track": "TRK-08", "dir": "", "long": false, "n": 7})
	_run([a, b], 0.3)
	var got := {}
	for e: Dictionary in b.events:
		got = e if e["t"] == "start" else got
	check(int(got.get("n", 0)) == 7 and got.get("track", "") == "TRK-08", "start reaches player 2: %s" % str(got))


func test_room_list_shows_empty_waiting_full_and_racing() -> void:
	var s := NetSlots.new()
	check(s.state(0) == NetSlots.State.EMPTY, "nobody heard: empty")
	s.heard(0, JSON.stringify({"t": "h", "id": "a", "seat": 1, "track": "TRK-08"}))
	check(s.state(0) == NetSlots.State.WAITING and s.track(0) == "TRK-08", "PLAYER 1 alone: waiting, with its course")
	s.heard(0, JSON.stringify({"t": "h", "id": "b", "seat": 2}))
	check(s.state(0) == NetSlots.State.FULL, "both seats: full")
	s.heard(0, JSON.stringify({"t": "h", "id": "a", "seat": 1, "race": true}))
	check(s.state(0) == NetSlots.State.RACING, "racing")
	check(s.state(1) == NetSlots.State.EMPTY and s.state(2) == NetSlots.State.EMPTY, "the other rooms are independent")
	s.step(NetSlots.LOST_S + 0.1)
	check(s.state(0) == NetSlots.State.EMPTY, "everyone silent: empty again")


func test_settings_change_is_announced_at_once() -> void:
	var a := NetRoom.new("aaaa0001")
	var b := NetRoom.new("bbbb0002")
	a.join()
	_run([a], 2.0)
	b.join()
	_run([a, b], 3.0)
	a.time_of_day = "night"
	a.weather = "rain"
	a.announce()
	_run([a, b], 0.2)
	check(b.peer.get("time", "") == "night" and b.peer.get("weather", "") == "rain", "PLAYER 2 sees PLAYER 1's settings within a moment")
	b.ready = true
	b.announce()
	_run([a, b], 0.2)
	check(bool(a.peer.get("ready", false)), "PLAYER 1 sees PLAYER 2 READY")


func test_round_trip_gives_the_message_delay() -> void:
	var a := NetRoom.new("aaaa0001")
	var b := NetRoom.new("bbbb0002")
	a.join()
	_run([a], 2.0)
	b.join()
	_run([a, b], 12.0)      # the bus delivers on the next step (dt 0.1): round trip ~0.1-0.2 s
	check(a.latency > 0.03 and a.latency < 0.15, "one-way delay measured from the round trip (%.3f s)" % a.latency)


func test_ready_is_for_the_settings_it_was_given_to() -> void:
	var a := NetRoom.new("aaaa0001")
	var b := NetRoom.new("bbbb0002")
	a.track = "TRK-01"
	a.weather = ""
	a.join()
	_run([a], 2.0)
	b.join()
	_run([a, b], 3.0)
	b.ready = true
	b.ready_sig = b.offered_sig()
	b.announce()
	_run([a, b], 0.3)
	check(a.peer_ready_for_current(), "READY for clear weather")
	a.weather = "rain"                       # the host changes a setting; PLAYER 2 has not seen it yet
	check(not a.peer_ready_for_current(), "the old READY does not count for rain, even before PLAYER 2 hears of it")


func _pair() -> Array[NetRoom]:
	var a := NetRoom.new("a")
	var b := NetRoom.new("b")
	a.join()
	_run([a], 2.0)
	b.join()
	_run([a, b], 3.0)
	a.begin(10)
	b.begin(10)
	_run([a, b], 0.3)
	return [a, b]


func test_reserved_seat_recovers_then_expires_once() -> void:
	var pair := _pair()
	var a := pair[0]
	var b := pair[1]
	a.step(4.0, [])
	check(a.remaining() > 0 and a.has_peer(), "brief outage has a countdown")
	var c := NetRoom.new("0")
	c.join()
	_run([a, c], 2.2)
	check(c.seat == NetRoom.Seat.FULL and a.peer.id == "b" and a.seat == 1, "third visitor cannot take a silent player's place")
	_run(pair, 1.2)
	check(a.remaining() == 0 and a.has_peer() and a.heat == 10, "same player resumes the heat")
	a.events.clear()
	a.step(NetRoom.LOST_S + 0.1, [{"id": "b", "t": "h", "seat": 2}])
	a.step(1.0, [])
	check(not a.has_peer() and a.events.size() == 1 and a.events[0].t == "left", "buffered hello after expiry cannot restore a stale session")


func test_confirmed_rematch_and_first_to_two() -> void:
	var pair := _pair()
	var a := pair[0]
	var b := pair[1]
	for i in 6:
		var heat := a.heat
		var action: String = ["swap", "next", "cup", "round", "round", "swap"][i]
		a.finish_ms = 52000
		a.choose(action)
		check(a.choice.is_empty(), "both times required")
		b.finish_ms = 52000 if i == 3 else 53000
		_run(pair, 1.2)
		check(a.rival_ms == b.finish_ms and b.rival_ms == a.finish_ms, "a lost finish is recovered by the next heartbeat")
		a.step(0.0, [{"id": "b", "t": "fin", "n": heat, "ms": 1}, {"id": "b", "t": "fin", "n": heat - 1, "ms": 2}])
		check(a.rival_ms == b.finish_ms, "duplicates and stale heats cannot rewrite the result")
		if i >= 3:
			var expected := [2 if i == 5 else (1 if i == 4 else 0), 0]
			check(a.score() == expected and b.score() == expected and a.continuing() == (i < 5), "same confirmed score, ties replay, stop at two")
		a.choose(action)
		_run(pair, 0.3)
		b.choose("next" if action != "next" else "swap")
		check(not b.agreed(), "guest can only confirm the offered action")
		b.choose(action)
		_run(pair, 0.3)
		var lead := a.lead
		check(a.agreed() and a.advance(heat + 1), "host can commit matching choices")
		a.outbox.clear()
		b.events.clear()
		_run(pair, 1.2)
		check(b.events.any(func(e: Dictionary) -> bool: return e.t == "advance" and e.n == heat + 1), "lost transition is repeated")
		check(b.advance(heat + 1) and not b.advance(heat + 1), "guest changes heat exactly once")
		check(a.cup == b.cup and a.lead == b.lead and a.lead != lead and a.grid_s(a.lead) > a.grid_s(lead), "both grids agree and leadership rotates")
		_run(pair, 0.3)


func test_race_exit_releases_both_seats_but_lobby_exit_only_one() -> void:
	for racing in [false, true]:
		var slots := NetSlots.new()
		slots.heard(0, {"t": "h", "id": "a", "seat": 1, "race": racing})
		slots.heard(0, {"t": "h", "id": "b", "seat": 2, "race": racing})
		slots.heard(0, {"t": "bye", "id": "c"})
		check(slots.players(0) == 2, "a visitor leaving cannot evict either racer")
		slots.heard(0, {"t": "bye", "id": "b"})
		check(slots.state(0) == (NetSlots.State.EMPTY if racing else NetSlots.State.WAITING), "no stale badge while returning from a race")
