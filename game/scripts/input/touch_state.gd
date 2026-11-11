class_name TouchState
extends RefCounted
## Pure multi-finger touch bookkeeping (no engine input dependency -> unit testable).
## Each finger index owns at most one control. A control is "down" while any finger owns it.

enum Ctl { NONE, LEFT, RIGHT, GAS, BRAKE, DRIFT, PAUSE, RESET, STICK }

## Edge-only controls fire once on touch-down and never latch as held.
const EDGE_CONTROLS: Array[int] = [Ctl.PAUSE, Ctl.RESET]

signal edge_pressed(ctl: int)

var _fingers: Dictionary = {}  # int finger index -> int Ctl
var _stick: float = 0.0         # analog steering from the floating stick, -1 (left) .. +1 (right)


func touch_down(index: int, ctl: int) -> void:
	if ctl in EDGE_CONTROLS:
		_fingers.erase(index)
		edge_pressed.emit(ctl)
		return
	if ctl == Ctl.NONE:
		_fingers.erase(index)
	else:
		_fingers[index] = ctl


## Finger moved; `ctl` is the control now under it (NONE = slid off every control).
## Sliding onto an edge control never triggers it.
func touch_move(index: int, ctl: int) -> void:
	if not _fingers.has(index):
		return  # finger started outside controls; ignore drags-in to avoid surprise input
	if _fingers[index] == Ctl.STICK:
		return  # the stick finger stays on the stick wherever it wanders (value comes via set_stick)
	if ctl == Ctl.NONE or ctl in EDGE_CONTROLS:
		_fingers.erase(index)
	else:
		_fingers[index] = ctl


## Analog steering from the finger that owns the floating stick. Ignored for any other finger.
func set_stick(index: int, value: float) -> void:
	if _fingers.get(index, Ctl.NONE) == Ctl.STICK:
		_stick = 0.0 if (is_nan(value) or is_inf(value)) else clampf(value, -1.0, 1.0)


## Finger lifted or the OS cancelled it (touchcancel) — same handling.
func touch_up(index: int) -> void:
	if _fingers.get(index, Ctl.NONE) == Ctl.STICK:
		_stick = 0.0      # letting go of the stick always centres the steering
	_fingers.erase(index)


## Focus lost / app backgrounded / orientation change: drop everything so nothing stays stuck.
func clear_all() -> void:
	_fingers.clear()
	_stick = 0.0


## Control currently owned by this finger (NONE if it owns nothing).
func ctl_of(index: int) -> int:
	return _fingers.get(index, Ctl.NONE)


func is_down(ctl: int) -> bool:
	for v: int in _fingers.values():
		if v == ctl:
			return true
	return false


func finger_count() -> int:
	return _fingers.size()


func steer_value() -> float:
	if is_down(Ctl.STICK):
		return _stick
	return (1.0 if is_down(Ctl.RIGHT) else 0.0) - (1.0 if is_down(Ctl.LEFT) else 0.0)


func debug_string() -> String:
	var names: PackedStringArray = []
	for c: int in [Ctl.LEFT, Ctl.RIGHT, Ctl.GAS, Ctl.BRAKE, Ctl.DRIFT]:
		if is_down(c):
			names.append(Ctl.keys()[c])
	if is_down(Ctl.STICK):
		names.insert(0, "STICK(%+.2f)" % _stick)
	return "%d finger(s) %s" % [finger_count(), "+".join(names)]
