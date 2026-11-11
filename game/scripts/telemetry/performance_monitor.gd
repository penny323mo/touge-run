class_name PerformanceMonitor
extends Node
## Frame-time sampler (Master Plan §14). Median FPS and p95 frame time over a rolling window.

const WINDOW := 7200  # frames (~120 s at 60 fps)

var _samples: PackedFloat32Array = PackedFloat32Array()
var _head: int = 0
var _count: int = 0
var elapsed: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_samples.resize(WINDOW)


func _process(delta: float) -> void:
	_samples[_head] = delta * 1000.0
	_head = (_head + 1) % WINDOW
	_count = mini(_count + 1, WINDOW)
	elapsed += delta


func reset() -> void:
	_head = 0
	_count = 0
	elapsed = 0.0


func stats() -> Dictionary:
	if _count == 0:
		return {"frames": 0}
	var arr: Array[float] = []
	for i in _count:
		arr.append(_samples[i])
	arr.sort()
	var median_ms: float = arr[_count / 2]
	var p95_ms: float = arr[mini(int(_count * 0.95), _count - 1)]
	return {
		"frames": _count,
		"window_s": snappedf(elapsed, 0.01),
		"median_fps": snappedf(1000.0 / maxf(median_ms, 0.001), 0.1),
		"p95_frame_ms": snappedf(p95_ms, 0.01),
		"max_frame_ms": snappedf(arr[_count - 1], 0.01),
		"engine_fps": Engine.get_frames_per_second(),
	}
