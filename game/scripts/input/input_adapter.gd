class_name InputAdapter
extends Node
## Merges keyboard + touch into one VehicleInputFrame per physics tick (SPEC-M0-001 §4).
## Runs before the car each tick (process_physics_priority = -100).

signal pause_requested
signal view_requested
signal frame_ready(frame: VehicleInputFrame)

const ACTIONS: Dictionary = {
	"tr_throttle": [KEY_W, KEY_UP],
	"tr_brake": [KEY_S, KEY_DOWN],
	"tr_left": [KEY_A, KEY_LEFT],
	"tr_right": [KEY_D, KEY_RIGHT],
	"tr_drift": [KEY_SPACE],
	"tr_reset": [KEY_R],
	"tr_pause": [KEY_ESCAPE, KEY_P],
	"tr_view": [KEY_C, KEY_V],
}

var touch: TouchState = TouchState.new()
var current: VehicleInputFrame = VehicleInputFrame.new()
## Steering from the phone's roll (-1..+1), fed by Main each frame; 0 when tilt steering is off.
var tilt_steer: float = 0.0
## Accelerator held for the player; BRAKE lifts it (ControlPrefs.auto_gas).
var auto_gas: bool = false
var _frame_id: int = 0
var _reset_latched: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100
	register_actions()
	touch.edge_pressed.connect(_on_touch_edge)


static func register_actions() -> void:
	for action: String in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: int in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("tr_pause"):
		pause_requested.emit()
	elif event.is_action_pressed("tr_reset"):
		_reset_latched = true
	elif event.is_action_pressed("tr_view"):
		view_requested.emit()


func _on_touch_edge(ctl: int) -> void:
	if ctl == TouchState.Ctl.PAUSE:
		pause_requested.emit()
	elif ctl == TouchState.Ctl.RESET:
		_reset_latched = true


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	current = sample()
	frame_ready.emit(current)


func sample() -> VehicleInputFrame:
	var f := VehicleInputFrame.new()
	var kb_steer := Input.get_action_strength("tr_right") - Input.get_action_strength("tr_left")
	f.steer = kb_steer + touch.steer_value() + tilt_steer
	f.throttle = maxf(Input.get_action_strength("tr_throttle"), 1.0 if touch.is_down(TouchState.Ctl.GAS) else 0.0)
	f.brake = maxf(Input.get_action_strength("tr_brake"), 1.0 if touch.is_down(TouchState.Ctl.BRAKE) else 0.0)
	if auto_gas:
		f.throttle = 0.0 if f.brake > 0.0 else 1.0
	f.drift = Input.is_action_pressed("tr_drift") or touch.is_down(TouchState.Ctl.DRIFT)
	f.reset = _reset_latched
	_reset_latched = false
	_frame_id += 1
	f.frame_id = _frame_id
	return f.sanitized()


## Called on focus loss, visibility change, pause, orientation change. Guarantees no stuck throttle.
func release_all() -> void:
	for action: String in ACTIONS:
		Input.action_release(action)
	touch.clear_all()
	_reset_latched = false
	tilt_steer = 0.0
	current = VehicleInputFrame.new()
