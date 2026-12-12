class_name SpeedFx
extends Node3D
## Sense-of-speed layer on the chase camera: wind streaks past the lens, a soft vignette and a
## little lens shake (high speed + wall hits). Purely visual; add as a child of the ChaseCamera.

const FROM_KMH := 85.0   ## touge corners are taken at 90-150 km/h: the effect has to live there
const FULL_KMH := 165.0
const SHAKE_SPEED := 0.012  ## metres of lens offset at top speed
const SHAKE_HIT := 0.16     ## metres at a full-trauma impact

var camera: ChaseCamera
var level: float = 0.0      ## 0..1, smoothed
var trauma: float = 0.0     ## 0..1, decays
var streaks_enabled: bool = true   ## turned off by the quality ladder on slow devices
var _streaks: CPUParticles3D
var _streak_mat: StandardMaterial3D
var _vignette: ColorRect
var _t: float = 0.0


## Road speed -> effect strength 0..1.
static func level_for(kmh: float) -> float:
	return smoothstep(FROM_KMH, FULL_KMH, kmh)


static func trauma_for(impact_speed: float) -> float:
	return clampf(impact_speed / 14.0, 0.15, 1.0)


func _ready() -> void:
	camera = get_parent() as ChaseCamera
	_streak_mat = StandardMaterial3D.new()
	_streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_streak_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_streak_mat.albedo_color = Color(1, 1, 1, 0.0)
	_streak_mat.disable_fog = true
	var box := BoxMesh.new()
	box.size = Vector3(0.028, 0.028, 3.2)
	box.material = _streak_mat
	_streaks = CPUParticles3D.new()
	_streaks.name = "Streaks"
	_streaks.mesh = box
	_streaks.amount = 48
	_streaks.lifetime = 0.42
	_streaks.local_coords = true
	_streaks.emitting = false
	_streaks.position = Vector3(0, -0.2, -24.0)
	_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_streaks.emission_ring_axis = Vector3(0, 0, 1)
	_streaks.emission_ring_radius = 7.5
	_streaks.emission_ring_inner_radius = 2.6
	_streaks.emission_ring_height = 6.0
	_streaks.direction = Vector3(0, 0, 1)
	_streaks.spread = 0.0
	_streaks.gravity = Vector3.ZERO
	_streaks.initial_velocity_min = 55.0
	_streaks.initial_velocity_max = 75.0
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_streaks)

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

	_streaks.emitting = streaks_enabled and level > 0.03
	_streak_mat.albedo_color.a = 0.34 * level
	(_vignette.material as ShaderMaterial).set_shader_parameter("strength", 0.55 * level + 0.3 * trauma)

	# Lens shake through the camera's frustum offsets, so the follow logic is untouched.
	if camera.steady:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	var amp := SHAKE_SPEED * level * level + SHAKE_HIT * trauma * trauma
	camera.h_offset = amp * (sin(_t * 47.0) * 0.6 + sin(_t * 83.0 + 1.3) * 0.4)
	camera.v_offset = amp * (sin(_t * 59.0 + 0.7) * 0.6 + sin(_t * 97.0) * 0.4)
