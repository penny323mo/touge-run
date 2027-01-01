class_name QualityLadder
extends RefCounted
## Which visual feature to give up next when the device cannot hold frame rate. Pure decision logic;
## main.gd applies the step. Order = least noticeable loss first.

const AUTO_KEY := "auto_quality_steps"
const STEPS := ["shadows", "msaa_glow", "fx", "scale"]
## A step is taken only while the median FPS is below its threshold.
const BELOW_FPS := {"shadows": 40.0, "msaa_glow": 34.0, "fx": 30.0, "scale": 28.0}


## `active` maps each step name to true while that feature is still on (for "scale": still at full
## resolution). Returns the step to drop now, or "" when nothing should change.
static func next_step(median_fps: float, active: Dictionary) -> String:
	for step: String in STEPS:
		if active.get(step, false):
			return step if median_fps < float(BELOW_FPS[step]) else ""
	return ""


# WebKit's backing buffer includes devicePixelRatio. Budget only the 3D pass,
# leaving the HUD and the touch coordinate system at native resolution.
# Start with four samples, then two. Keep the saved tier numbers stable.
# Older saves used both steps 3 and 4 for the low-effects tier.
const PHONE_PIXELS := [3000000.0, 1800000.0, 920000.0, 520000.0, 520000.0]


static func phone_msaa(step: int) -> Viewport.MSAA:
	if step == 0:
		return Viewport.MSAA_4X
	return Viewport.MSAA_2X if step == 1 else Viewport.MSAA_DISABLED


static func phone_scale(pixels: Vector2i, low: bool, step: int = 0) -> float:
	var budget: float = PHONE_PIXELS[-1] if low else PHONE_PIXELS[step]
	var area := maxi(pixels.x * pixels.y, 1)
	return minf(0.75 if low else 1.0, sqrt(budget / area))


# Use separate, short windows for phone adaptation. The telemetry median can
# still be 60 after several seconds at 24 fps. Never sort a frame history here.
var _seconds := 0.0
var _frames := 0
var _late := 0
var _quick := 0
var _interruptions := 0
## Read only when sample_phone reports a drop, before applying the next tier.
var temporary_drop := false
var _under_load := false
var _moving := true
var _smooth_windows := 0


func _clear_window() -> void:
	_seconds = 0.0
	_frames = 0
	_late = 0
	_quick = 0
	_interruptions = 0
	_moving = true


func reset() -> void:
	_clear_window()
	temporary_drop = false
	_under_load = false
	_smooth_windows = 0


## Twenty complete moving windows must end at the flag. Never change
## the render target as a reward while the player is steering.
func next_grid_tier(current: int) -> int:
	if current <= 0 or _smooth_windows < 20 or not _moving or _late > 0:
		return current
	# The finish can arrive partway through the next window. A slow
	# final stretch still counts even if no single frame reached 40 ms.
	if _seconds > 0.0 and _frames / _seconds < 57.0:
		return current
	return 2 if current >= 3 else current - 1


func sample_phone(delta: float, moving := true) -> bool:
	_moving = _moving and moving
	_seconds += minf(delta, 0.15)
	_frames += 1
	if delta <= 0.025:
		_quick += 1
	elif delta >= 0.040:
		_late += 1
		if delta >= 0.100:
			_interruptions += 1
	if _seconds < 1.5:
		return false
	var fps := _frames / _seconds
	var slow := fps < 40.0 or _late * 10 >= _frames
	# One severe window, or two consecutive uneven windows. Ignore one-off hitches.
	var drop := fps < 27.0 or (slow and _under_load)
	_smooth_windows = _smooth_windows + 1 if _moving and fps >= 57.0 and _late == 0 else 0
	# Long gaps in an otherwise responsive window still need protection
	# now. They alone are poor evidence for lowering the next race's budget.
	temporary_drop = drop and _interruptions >= 2 and _quick * 2 > _frames
	_clear_window()
	_under_load = slow
	return drop
