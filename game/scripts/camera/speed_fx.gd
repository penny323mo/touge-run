class_name SpeedFx
extends Node3D
## Integrate near detail over a short shutter interval. Only the track
## materials see it, leaving the car, turn signs, brake lights and HUD sharp.

const FROM_KMH := 85.0   ## touge corners are taken at 90-150 km/h: the effect has to live there
const FULL_KMH := 165.0
const SHAKE_SPEED := 0.012  ## metres of lens offset at top speed
const SHAKE_HIT := 0.16     ## metres at a full-trauma impact

var camera: ChaseCamera
var level: float = 0.0      ## 0..1, smoothed
var trauma: float = 0.0     ## 0..1, decays
var motion_enabled: bool = true
var materials: Array[ShaderMaterial] = []
var _metres := 0.0
var _vignette: ColorRect
var _t: float = 0.0


## Road speed -> effect strength 0..1.
static func level_for(kmh: float) -> float:
	return smoothstep(FROM_KMH, FULL_KMH, kmh)


static func trauma_for(impact_speed: float) -> float:
	return clampf(impact_speed / 14.0, 0.15, 1.0)


## 1/100 s, bounded at 43 cm. A stationary or slow car has no blur.
static func shutter_for(speed_mps: float) -> float:
	return minf(0.43, 0.01 * absf(speed_mps)) * smoothstep(8.0, 24.0, absf(speed_mps))


func _ready() -> void:
	camera = get_parent() as ChaseCamera
	var layer := CanvasLayer.new()
	layer.layer = -1                     # above the 3D view, below HUD and touch controls
	add_child(layer)
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://game/assets/shaders/speed_vignette.gdshader")
	_vignette.material = sm
	layer.add_child(_vignette)
	if camera != null and camera.target != null:
		camera.target.wall_hit.connect(func(impact: float) -> void: trauma = maxf(trauma, trauma_for(impact)))


func _process(dt: float) -> void:
	if camera == null or camera.target == null:
		return
	var car := camera.target
	level = lerpf(level, level_for(car.state.speed() * 3.6), 1.0 - exp(-4.0 * dt))
	trauma = maxf(0.0, trauma - 2.2 * dt)
	_t += dt

	var distance := snappedf(shutter_for(car.state.speed()), 0.005) if motion_enabled and not camera.steady else 0.0
	if distance != _metres:
		_metres = distance
		for mat in materials:
			mat.set_shader_parameter("shutter_m", distance)
	(_vignette.material as ShaderMaterial).set_shader_parameter("strength", 0.28 * level + 0.3 * trauma)

	# Lens shake through the camera's frustum offsets, so the follow logic is untouched.
	if camera.steady:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	var amp := SHAKE_SPEED * level * level + SHAKE_HIT * trauma * trauma
	camera.h_offset = amp * (sin(_t * 47.0) * 0.6 + sin(_t * 83.0 + 1.3) * 0.4)
	camera.v_offset = amp * (sin(_t * 59.0 + 0.7) * 0.6 + sin(_t * 97.0) * 0.4)
