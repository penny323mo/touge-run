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
