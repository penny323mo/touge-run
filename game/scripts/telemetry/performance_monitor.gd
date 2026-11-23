class_name PerformanceMonitor
extends Node
## Frame-time sampler (Master Plan §14). Median FPS and p95 frame time over a rolling window.

const WINDOW := 7200  # frames (~120 s at 60 fps)

var _samples: PackedFloat32Array = PackedFloat32Array()
var _head: int = 0
var _count: int = 0
var elapsed: float = 0.0
## stats() is read every frame (HUD, auto quality, browser checks) but sorting the window costs ~0.8 ms
## natively, several ms in a phone browser, and that cost dragged the very frame rate it measured
## down (2026-11-23). The numbers are worked out at most every REFRESH_S and reused in between.
const REFRESH_S := 0.5
var _cache: Dictionary = {}
var _cache_age: float = INF


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_samples.resize(WINDOW)


func _process(delta: float) -> void:
	_samples[_head] = delta * 1000.0
	_head = (_head + 1) % WINDOW
	_count = mini(_count + 1, WINDOW)
	elapsed += delta
	_cache_age += delta


func reset() -> void:
	_head = 0
	_count = 0
	elapsed = 0.0
	_cache = {}
	_cache_age = INF


func stats() -> Dictionary:
	if _count == 0:
		return {"frames": 0}
	if _cache_age < REFRESH_S and not _cache.is_empty():
		return _cache
	_cache_age = 0.0
	var arr := _samples.slice(0, _count)       # packed: copied and sorted natively
	arr.sort()
	var median_ms: float = arr[_count / 2]
	var p95_ms: float = arr[mini(int(_count * 0.95), _count - 1)]
	_cache = {
		"frames": _count,
		"window_s": snappedf(elapsed, 0.01),
		"median_fps": snappedf(1000.0 / maxf(median_ms, 0.001), 0.1),
		"p95_frame_ms": snappedf(p95_ms, 0.01),
		"max_frame_ms": snappedf(arr[_count - 1], 0.01),
		"engine_fps": Engine.get_frames_per_second(),
		# this frame's render load (hardware independent: how heavy a scene is for a phone)
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
	}
	return _cache
