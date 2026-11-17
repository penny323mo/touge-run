class_name NetLink
extends Node
## The online room connection, kept on the tree root so it survives the menu -> race scene change.
## Moves NetRoom's messages through the web shell (window.__tougeNet: Supabase Realtime, or a
## BroadcastChannel between tabs of one browser). Off the web (headless tests) it uses an in-process
## bus, so two NetLinks in one test talk to each other.

const NODE_NAME := "NetLink"

var room: NetRoom
var code: String = ""
var _web: bool = false
static var _bus: Dictionary = {}      ## code -> Array of [sender NetLink, message] (off-web only)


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


## Random 4-digit room code.
static func new_code() -> String:
	return "%04d" % randi_range(1000, 9999)


func _ready() -> void:
	_web = OS.has_feature("web")
	room = NetRoom.new()


func open(room_code: String) -> void:
	close()
	code = room_code
	_read = (_bus.get(code, []) as Array).size()
	room = NetRoom.new(room.id if room != null else "")
	room.car = GameConfig.car_id
	room.paint = CarCatalog.paint_index(GameConfig.car_id)
	if _web:
		JavaScriptBridge.eval("window.__tougeNet && window.__tougeNet.open(%s)" % JSON.stringify(code), true)
		JavaScriptBridge.eval("window.__tougeNet && window.__tougeNet.setBye(%s)" % JSON.stringify(room.bye_message()), true)
	room.join()


func close() -> void:
	if code == "":
		return
	room.outbox.clear()
	_post(room.bye_message())
	if _web:
		JavaScriptBridge.eval("window.__tougeNet && window.__tougeNet.close()", true)
	code = ""


func is_open() -> bool:
	return code != ""


## "open", "connecting", "error", "closed" (+ ":local" when only same-browser tabs can meet).
func status() -> String:
	if not _web:
		return "open:local" if is_open() else "closed"
	return str(JavaScriptBridge.eval("window.__tougeNet ? window.__tougeNet.status() : 'error'", true))


func _process(delta: float) -> void:
	if not is_open():
		return
	room.step(delta, _drain())
	for m: String in room.outbox:
		_post(m)
	room.outbox.clear()


func _post(m: String) -> void:
	if _web:
		JavaScriptBridge.eval("window.__tougeNet && window.__tougeNet.send(%s)" % JSON.stringify(m), true)
	else:
		if not _bus.has(code):
			_bus[code] = []
		(_bus[code] as Array).append([get_instance_id(), m])


func _drain() -> Array:
	if _web:
		var s := str(JavaScriptBridge.eval("window.__tougeNet ? window.__tougeNet.drain() : '[]'", true))
		var a: Variant = JSON.parse_string(s)
		return a if a is Array else []
	return _fresh(_bus.get(code, []))


var _read: int = 0                    ## off-web bus: messages of this room already read


func _fresh(q: Array) -> Array:
	var out: Array = []
	for i in range(mini(_read, q.size()), q.size()):
		if int(q[i][0]) != get_instance_id():
			out.append(q[i][1])
	_read = q.size()
	return out


## Pull the game-facing events (start / go / st / fin / left) out of the room.
func take_events() -> Array[Dictionary]:
	var e := room.events.duplicate()
	room.events.clear()
	return e
