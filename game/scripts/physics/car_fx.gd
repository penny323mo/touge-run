class_name CarFx
extends Node3D
## Feel layer for the car: synthesized engine / tyre / wind / impact audio and rear-tyre smoke.
## Reads the car's state only; never affects handling. Add as a child of the ArcadeCar.

const AUDIO := "res://game/assets/audio/"

var car: ArcadeCar
var _engine: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _impact: AudioStreamPlayer
var _smoke: Array[CPUParticles3D] = []
var _sparks: CPUParticles3D
var _rpm: float = 900.0
var _skid_level: float = 0.0
## Loose surface (snow): the rear wheels throw a spray whenever the car is moving, not only in a slide.
var loose_surface: bool = false
## Wet road (city puddles): a finer spray off the rear wheels, only at speed.
var wet_surface: bool = false
## Throttle held on the start line while the car is locked (0..1): free-revs the engine note.
var rev_throttle: float = 0.0
var _launch_t: float = 0.0
## Rubber marks left on the road by the rear tyres while they slide (drawn in world space).
var marks_enabled: bool = true
var _trails: Array[SkidTrail] = [SkidTrail.new(), SkidTrail.new()]
var _marks: MeshInstance3D
var _marks_mesh: ImmediateMesh
const MARK_TINT := Color(0.03, 0.03, 0.035, 0.62)
const MARK_TINT_LOOSE := Color(0.32, 0.36, 0.42, 0.5)      ## on snow: packed, greyer snow rather than rubber


func _ready() -> void:
	car = get_parent() as ArcadeCar
	_engine = _player("engine", true)
	_skid = _player("skid", true)
	_wind = _player("wind", true)
	_impact = _player("impact", false)
	car.wall_hit.connect(_on_wall_hit)
	_sparks = _make_sparks()
	add_child(_sparks)
	var hx := car.spec.width * 0.5 - 0.15
	for sx: float in [-1.0, 1.0]:
		var p := _make_smoke()
		p.position = Vector3(sx * hx, 0.15, car.spec.wheelbase * 0.5)
		add_child(p)
		_smoke.append(p)
	_marks_mesh = ImmediateMesh.new()
	_marks = MeshInstance3D.new()
	_marks.name = "SkidMarks"
	_marks.mesh = _marks_mesh
	_marks.top_level = true                 # the marks stay on the road, not on the car
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks.extra_cull_margin = 16384.0      # one mesh spread along the road: never cull it by its (stale) bounds
	var mm := ShaderMaterial.new()
	mm.shader = load("res://game/assets/shaders/skid.gdshader")
	mm.render_priority = -1                 # under the smoke
	_marks.material_override = mm
	add_child(_marks)
	_marks.global_transform = Transform3D.IDENTITY


func _player(name: String, autoplay: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = name.capitalize()
	if ResourceLoader.exists(AUDIO + name + ".res"):
		p.stream = load(AUDIO + name + ".res")
	p.volume_db = -60.0
	add_child(p)
	# Headless runs (tests, bakes) have no audio device: the dummy driver never retires playbacks,
	# so starting loops there only produces "resources still in use at exit".
	if autoplay and p.stream != null and DisplayServer.get_name() != "headless":
		p.play()
	return p


func _make_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 26
	p.lifetime = 0.75
	p.local_coords = false
	p.direction = Vector3(0, 0.35, 1.0)
	p.spread = 28.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, 0.9, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.34))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.5)
	p.mesh = quad
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var m := ShaderMaterial.new()
	m.shader = load("res://game/assets/shaders/smoke.gdshader")
	m.set_shader_parameter("tex", tex)
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _process(delta: float) -> void:
	if car == null:
		return
	var t := car.telemetry
	var kmh := t.speed_kmh
	var inp := car.input_frame
	var reverse := t.forward_speed_mps < -0.5
	# Engine: pitch follows the displayed revs (so gear changes are audible), louder on throttle.
	_rpm = lerpf(_rpm, maxf(GearDisplay.rpm_for(kmh, reverse) + inp.throttle * 350.0, free_rev_rpm(rev_throttle)), 1.0 - exp(-10.0 * delta))
	_engine.pitch_scale = clampf(_rpm / 2400.0, 0.4, 3.6)
	_engine.volume_db = lerpf(_engine.volume_db, lerpf(-15.0, -6.0, maxf(inp.throttle, rev_throttle)), 1.0 - exp(-8.0 * delta))
	# Tyres: squeal with slip angle, harder with speed; also under heavy braking.
	var sliding := t.drift_state == "DRIFTING" or t.drift_state == "INITIATING"
	var slip := clampf((absf(t.slip_angle_deg) - 5.0) / 22.0, 0.0, 1.0)
	var brake_squeal := inp.brake * clampf((kmh - 40.0) / 80.0, 0.0, 0.6)
	var target := maxf(slip, brake_squeal) * clampf(kmh / 50.0, 0.0, 1.0) if t.on_ground else 0.0
	# quick to come in, slower to die away: a slide that ends does not cut the sound off
	_skid_level = lerpf(_skid_level, target, 1.0 - exp(-(12.0 if target > _skid_level else 5.0) * delta))
	_skid.volume_db = linear_to_db(maxf(skid_gain(_skid_level), 0.0001))
	_skid.pitch_scale = skid_pitch(_skid_level, kmh)
	_wind.volume_db = linear_to_db(maxf(pow(clampf(kmh / 190.0, 0.0, 1.0), 1.6) * 0.5, 0.0001))
	_wind.pitch_scale = 0.8 + 0.5 * clampf(kmh / 190.0, 0.0, 1.0)
	_launch_t = maxf(0.0, _launch_t - delta)
	var smoking := t.on_ground and ((sliding and kmh > 35.0) or (loose_surface and kmh > 25.0) or (wet_surface and kmh > spray_from_kmh()) or _launch_t > 0.0)
	for p in _smoke:
		p.emitting = smoking
	_lay_marks(mark_strength(_skid_level, kmh, t.on_ground, sliding))


## How hard the rear tyres are marking the road, 0..1 (0 = no mark): a real slide at speed, or a
## heavy stop. Below the threshold nothing is drawn, so ordinary cornering leaves the road clean.
static func mark_strength(skid_level: float, kmh: float, on_ground: bool, sliding: bool) -> float:
	if not on_ground or kmh < 25.0 or skid_level < 0.22:
		return 0.0
	return clampf((skid_level - 0.22) / 0.4, 0.15, 1.0) * (1.0 if sliding else 0.7)


func _lay_marks(strength: float) -> void:
	if not marks_enabled:
		strength = 0.0
	var xf := car.global_transform
	var hx := car.spec.width * 0.5 - 0.15
	var changed := false
	for i in 2:
		var wheel := xf * Vector3((-hx if i == 0 else hx), 0.035, car.spec.wheelbase * 0.5)
		changed = _trails[i].lay(wheel, xf.basis.x, strength) or changed
	if changed:
		_redraw_marks()


func _redraw_marks() -> void:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var tint := MARK_TINT_LOOSE if loose_surface else MARK_TINT
	for tr in _trails:
		tr.append_to(verts, colors, tint)
	_marks_mesh.clear_surfaces()
	if verts.is_empty():
		return
	_marks_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in verts.size():
		_marks_mesh.surface_set_color(colors[i])
		_marks_mesh.surface_add_vertex(verts[i])
	_marks_mesh.surface_end()


## Wipe the marks (restart).
func clear_marks() -> void:
	for tr in _trails:
		tr.clear()
	if _marks_mesh != null:
		_marks_mesh.clear_surfaces()


## Tyre noise level (linear) for a slide intensity 0..1: stays under the engine (0.5 on throttle).
static func skid_gain(level: float) -> float:
	return clampf(level, 0.0, 1.0) * 0.4


## Tyre noise pitch: deeper at low speed, a little higher in a hard, fast slide. Narrow range on
## purpose: a wide sweep makes the loop sound like a siren.
static func skid_pitch(level: float, kmh: float) -> float:
	return 0.86 + 0.12 * clampf(kmh / 150.0, 0.0, 1.0) + 0.08 * clampf(level, 0.0, 1.0)


## Road speed above which a wet road throws visible spray.
static func spray_from_kmh() -> float:
	return 70.0


## Engine speed while free-revving on the line: idle at no throttle, near the limiter at full.
static func free_rev_rpm(throttle: float) -> float:
	return 0.0 if throttle <= 0.0 else lerpf(1500.0, 6800.0, clampf(throttle, 0.0, 1.0))


## GO with the engine on the boil: a short burst of wheelspin smoke off the line.
func launch() -> void:
	if rev_throttle > 0.5:
		_launch_t = 0.9
	rev_throttle = 0.0


## Displayed engine speed (HUD tachometer follows the same value the sound uses).
func rpm() -> float:
	return _rpm


## One-shot spark burst, fired at the contact point of a wall hit.
func _make_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Sparks"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 22
	p.lifetime = 0.45
	p.local_coords = false
	p.direction = Vector3(0, 0.6, 0)
	p.spread = 75.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.5
	p.gravity = Vector3(0, -12.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.92, 0.6, 1.0))
	fade.set_color(1, Color(1.0, 0.4, 0.05, 0.0))
	p.color_ramp = fade
	var box := BoxMesh.new()
	box.size = Vector3(0.06, 0.06, 0.26)
	p.mesh = box
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## World position of the wall contact from the car's last move, or the car's flank if none is reported.
func _contact_point() -> Vector3:
	for i in car.get_slide_collision_count():
		var c := car.get_slide_collision(i)
		if absf(c.get_normal().y) < 0.5:
			return c.get_position()
	return car.global_position + Vector3.UP * 0.4


func _on_wall_hit(impact_speed: float) -> void:
	if impact_speed > 1.5:
		_sparks.global_position = _contact_point() + Vector3.UP * 0.15
		_sparks.amount = 16 + int(clampf(impact_speed, 0.0, 14.0) * 2.5)
		_sparks.restart()
	if _impact.stream == null or DisplayServer.get_name() == "headless":
		return
	_impact.volume_db = linear_to_db(clampf(impact_speed / 14.0, 0.15, 1.0) * 0.9)
	_impact.pitch_scale = randf_range(0.85, 1.15)
	_impact.play()


## Stop the looping players when the car leaves the tree; otherwise the audio server keeps their
## playbacks (and streams) alive past scene changes and reports them as leaked at exit.
func _exit_tree() -> void:
	for p: AudioStreamPlayer in [_engine, _skid, _wind, _impact]:
		if p != null:
			p.stop()
			p.stream = null
