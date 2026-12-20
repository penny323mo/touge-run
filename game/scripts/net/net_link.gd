class_name NetLink
extends Node
## The online connection, kept on the tree root so it survives the menu -> race scene change.
## Room list: listens to the NetSlots.SLOTS room channels ("room1".."room3") and keeps NetSlots up to
## date. In a room: one NetRoom on that slot's channel. Messages go through the web shell
## (window.__tougeNet: Supabase Realtime, or a BroadcastChannel between tabs of one browser). Off the
## web (headless tests) an in-process bus stands in, so two NetLinks in one test talk to each other.

const NODE_NAME := "NetLink"

var room: NetRoom
var slots := NetSlots.new()
var slot: int = -1                    ## room slot this player is in (0-based), -1 = none
var code: String = ""                 ## channel of that room ("" = not in a room)
var watching: bool = false
var _web: bool = false
var _last_tick := 0
var _read: Dictionary = {}            ## off-web bus: channel -> messages already read
static var _bus: Dictionary = {}      ## channel -> Array of [sender instance id, message] (off-web only)


static func get_link(tree: SceneTree) -> NetLink:
	return tree.root.get_node_or_null(NODE_NAME) as NetLink


static func ensure(tree: SceneTree) -> NetLink:
	var l := get_link(tree)
	if l == null:
		l = NetLink.new()
		l.name = NODE_NAME
		l.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child(l)
	return l


static func channel(i: int) -> String:
	return "room%d" % (i + 1)


func _ready() -> void:
	_web = OS.has_feature("web")
	room = NetRoom.new()


## Room list page: listen to every room.
func watch(on: bool) -> void:
	if on == watching:
		return
	watching = on
	for i in NetSlots.SLOTS:
		if i == slot:
			continue
		if on:
			_open(channel(i))
		else:
			_close(channel(i))


func join(i: int) -> void:
	leave()
	slot = i
	code = channel(i)
	room = NetRoom.new(room.id if room != null else "")
	room.car = GameConfig.car_id
	room.paint = CarCatalog.paint_index(GameConfig.car_id)
	if not watching:
		_open(code)
	if _web:
		JavaScriptBridge.eval("window.__tougeNet && window.__tougeNet.setBye(%s, %s)" % [JSON.stringify(code), JSON.stringify(room.bye_message())], true)
	room.join()


func leave() -> void:
	if code == "":
		return
	room.outbox.clear()
	_post(code, room.bye_message())
	slots.heard(slot, room.bye_message())
	if not watching:
		_close(code)
	code = ""
	slot = -1


func is_open() -> bool:
	return code != ""


## "open", "connecting", "error", "closed" (+ ":local" when only same-browser tabs can meet).
func status() -> String:
	var ch := code if code != "" else channel(0)
	if not _web:
		return "open:local"
	return str(JavaScriptBridge.eval("window.__tougeNet ? window.__tougeNet.status(%s) : 'error'" % JSON.stringify(ch), true))


func _process(delta: float) -> void:
	if _web:
		var now := Time.get_ticks_msec()
		if _last_tick > 0:
			delta = (now - _last_tick) / 1000.0
		_last_tick = now
	slots.step(delta)
	for i in NetSlots.SLOTS:
		var ch := channel(i)
		if not (watching or ch == code):
			continue
		var msgs := _drain(ch)
		for m: Variant in msgs:
			slots.heard(i, m)
		if ch == code:
			room.step(delta, msgs)
	if code != "":
		# what we say is also what the room list shows for our own room
		for m: String in room.outbox:
			_post(code, m)
			slots.heard(slot, m)
		room.outbox.clear()


func _open(ch: String) -> void:
	_read[ch] = (_bus.get(ch, []) as Array).size()
	if _web:
		JavaScriptBridge.eval("window.__tougeNet && window.__tougeNet.open(%s)" % JSON.stringify(ch), true)


func _close(ch: String) -> void:
	if _web:
		JavaScriptBridge.eval("window.__tougeNet && window.__tougeNet.close(%s)" % JSON.stringify(ch), true)


func _post(ch: String, m: String) -> void:
	if _web:
		JavaScriptBridge.eval("window.__tougeNet && window.__tougeNet.send(%s, %s)" % [JSON.stringify(ch), JSON.stringify(m)], true)
	else:
		if not _bus.has(ch):
			_bus[ch] = []
		(_bus[ch] as Array).append([get_instance_id(), m])


func _drain(ch: String) -> Array:
	if _web:
		var s := str(JavaScriptBridge.eval("window.__tougeNet ? window.__tougeNet.drain(%s) : '[]'" % JSON.stringify(ch), true))
		var a: Variant = JSON.parse_string(s)
		return a if a is Array else []
	var q: Array = _bus.get(ch, [])
	var out: Array = []
	for k in range(mini(int(_read.get(ch, 0)), q.size()), q.size()):
		if int(q[k][0]) != get_instance_id():
			out.append(q[k][1])
	_read[ch] = q.size()
	return out


## Pull the game-facing events (start / go / st / fin / left) out of the room.
func take_events() -> Array[Dictionary]:
	var e := room.events.duplicate()
	room.events.clear()
	return e
