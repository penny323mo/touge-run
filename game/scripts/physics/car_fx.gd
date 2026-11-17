class_name CarFx
extends Node3D
## Feel layer for the car: engine / tyre / wind / impact audio, tyre smoke and snow spray.
## Engine: two recorded loops crossfaded by revs (idle-ish and mid-range, pitched from their measured
## firing frequency) plus the synthesized note for the top end; overrun pops when the throttle is
## snapped shut at high revs. Tyres: a recorded squeal on tarmac, the synthesized scrub on snow.
## Reads the car's state only; never affects handling. Add as a child of the ArcadeCar.

const AUDIO := "res://game/assets/audio/"

var car: ArcadeCar
var _engine: AudioStreamPlayer          ## synthesized note: the top end
var _eng_low: AudioStreamPlayer         ## recorded loop around ENG_LOW_RPM
var _eng_mid: AudioStreamPlayer         ## recorded loop around ENG_MID_RPM
var _pop: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _impact: AudioStreamPlayer
var _smoke: Array[CPUParticles3D] = []    ## trail left in the air: rear left, rear right, front left, front right
var _puff: Array[CPUParticles3D] = []
var _spray: Array[CPUParticles3D] = []    ## wet road: fine water mist off the rear tyres     ## dense smoke right at each tyre (moves with the car), same order
var _snow: Array[CPUParticles3D] = []     ## snow lumps thrown by each wheel (snow courses)
var _throttle_was: float = 0.0
var _pops_left: int = 0
var _pop_t: float = 0.0
## Engine speed each recording was made at (firing frequency x 30 for a four-cylinder; measured by
## tools/audio/prep_recordings.py: 43.4 Hz and 87.2 Hz).
const ENG_LOW_RPM := 1302.0
const ENG_MID_RPM := 2616.0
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
	_eng_low = _player("engine_low", true)
	_eng_mid = _player("engine_mid", true)
	_pop = _player("pop", false)
	# tarmac: the recorded squeal; snow: the synthesized scrub (a squeal on snow sounds wrong)
	_skid = _player("skid" if loose_surface else "skid_rec", true)
	_wind = _player("wind", true)
	_impact = _player("impact", false)
	car.wall_hit.connect(_on_wall_hit)
	_sparks = _make_sparks()
	add_child(_sparks)
	var hx := car.spec.width * 0.5 - 0.15
	for front: bool in [false, true]:
		for sx: float in [-1.0, 1.0]:
			var pos := Vector3(sx * hx, 0.12, car.spec.wheelbase * 0.5 * (-1.0 if front else 1.0))
			var p := _make_smoke()
			if front:
				p.amount = 18                  # the fronts scrub far less than the driven rears
				p.scale_amount_max = 0.8
			p.position = pos
			add_child(p)
			_smoke.append(p)
			var pf := _make_tyre_puff()
			pf.direction = Vector3(sx * 0.7, 0.55, 1.0).normalized()   # rolls out of the tyre's outer side
			if front:
				pf.amount = 12
			pf.position = pos + Vector3(sx * 0.12, 0.0, 0.0)
			add_child(pf)
			_puff.append(pf)
			if not front and wet_surface:
				var sp := _make_spray()
				sp.position = pos + Vector3(0, -0.05, 0.2)
				add_child(sp)
				_spray.append(sp)
			if loose_surface:
				var s := _make_snow_lumps()
				s.position = pos + Vector3(0, -0.05, 0)
				add_child(s)
				_snow.append(s)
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
	# Real drift smoke: thick and tight where the tyre meets the road, then left behind, swelling and
	# thinning as it hangs in the air. Starts small (a tyre-sized puff), not a cloud around the car.
	p.amount = 64
	p.lifetime = 1.3
	p.local_coords = false
	p.direction = Vector3(0, 0.3, 1.0)
	p.spread = 22.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0, 0.45, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.85
	p.scale_amount_max = 1.15
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.22))
	grow.add_point(Vector2(0.25, 0.7))
	grow.add_point(Vector2(1, 1.9))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.0)])
	p.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.6)
	p.mesh = quad
	p.material_override = _smoke_material()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


var _smoke_mat: ShaderMaterial

## Soft round puff (radial gradient), shared by the trail and the tyre puffs.
func _smoke_material() -> ShaderMaterial:
	if _smoke_mat != null:
		return _smoke_mat
	var g := Gradient.new()
	# soft falloff all the way to the rim: many overlapping puffs read as one smoke, not as discs
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	_smoke_mat = ShaderMaterial.new()
	_smoke_mat.shader = load("res://game/assets/shaders/smoke.gdshader")
	_smoke_mat.set_shader_parameter("tex", tex)
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_CELLULAR       # round cells: billows, not streaks
	nz.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	nz.frequency = 0.045
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = 3
	var nt := NoiseTexture2D.new()
	nt.noise = nz
	nt.width = 128
	nt.height = 128
	nt.seamless = true
	nt.normalize = true
	_smoke_mat.set_shader_parameter("billow", nt)
	_smoke_mat.set_shader_parameter("shade", 0.18 if loose_surface else 0.38)
	_smoke_mat.set_shader_parameter("max_alpha", 0.85 if not loose_surface else 0.45)    # powder: thinner, or a slide is a whiteout
	# rubber smoke is a slightly warm grey-white, not pure white; powder snow is blue-white
	_smoke_mat.set_shader_parameter("tint", Color(0.97, 0.98, 1.0) if loose_surface else Color(0.88, 0.88, 0.87))
	return _smoke_mat


func _process(delta: float) -> void:
	if car == null:
		return
	var t := car.telemetry
	var kmh := t.speed_kmh
	var inp := car.input_frame
	var reverse := t.forward_speed_mps < -0.5
	# Engine: pitch follows the displayed revs (so gear changes are audible), louder on throttle.
	_rpm = lerpf(_rpm, maxf(GearDisplay.rpm_for(kmh, reverse) + inp.throttle * 350.0, free_rev_rpm(rev_throttle)), 1.0 - exp(-10.0 * delta))
	var load := maxf(inp.throttle, rev_throttle)
	var mix := engine_mix(_rpm, load) * (1.0 - 0.45 * clampf(_skid_level * 1.5, 0.0, 1.0))   # the squeal comes through
	var k := 1.0 - exp(-8.0 * delta)
	_eng_low.pitch_scale = clampf(_rpm / ENG_LOW_RPM, 0.5, 2.4)
	_eng_mid.pitch_scale = clampf(_rpm / ENG_MID_RPM, 0.45, 3.2)
	_engine.pitch_scale = clampf(_rpm / 2400.0, 0.4, 3.6)
	_eng_low.volume_db = lerpf(_eng_low.volume_db, linear_to_db(maxf(mix.x, 0.0001)), k)
	_eng_mid.volume_db = lerpf(_eng_mid.volume_db, linear_to_db(maxf(mix.y, 0.0001)), k)
	_engine.volume_db = lerpf(_engine.volume_db, linear_to_db(maxf(mix.z, 0.0001)), k)
	_overrun_pops(inp.throttle, delta)
	# Tyres squeal only in a real slide (or a hard stop at speed): ordinary cornering is quiet.
	var sliding := is_sliding(t.drift_state, t.slip_angle_deg, kmh) and t.on_ground
	var slip := clampf((absf(t.slip_angle_deg) - 7.0) / 18.0, 0.0, 1.0) if sliding else 0.0
	var brake_squeal := inp.brake * clampf((kmh - 40.0) / 80.0, 0.0, 0.6)
	var target := maxf(slip, brake_squeal) * clampf(kmh / 50.0, 0.0, 1.0) if t.on_ground else 0.0
	# quick to come in, slower to die away: a slide that ends does not cut the sound off
	_skid_level = lerpf(_skid_level, target, 1.0 - exp(-(12.0 if target > _skid_level else 5.0) * delta))
	_skid.volume_db = linear_to_db(maxf(skid_gain(_skid_level), 0.0001))
	_skid.pitch_scale = skid_pitch(_skid_level, kmh)
	_wind.volume_db = linear_to_db(maxf(pow(clampf(kmh / 190.0, 0.0, 1.0), 1.6) * 0.5, 0.0001))
	_wind.pitch_scale = 0.8 + 0.5 * clampf(kmh / 190.0, 0.0, 1.0)
	_launch_t = maxf(0.0, _launch_t - delta)
	# smoke only from a tyre that is actually sliding (or snow being kicked up); a wet road throws a
	# thin water mist instead (its own emitter), never smoke
	var rear := t.on_ground and (sliding or (loose_surface and kmh > 25.0) or _launch_t > 0.0)
	for sp in _spray:
		sp.emitting = t.on_ground and wet_surface and kmh > spray_from_kmh()
	# the fronts only in a real slide (all four tyres sideways), or kicking up snow
	var front := t.on_ground and sliding and kmh > 35.0 and absf(t.slip_angle_deg) > 12.0
	# Smoke leaves the tyre with most of the car's speed and is slowed by the air: the cloud trails the
	# car through the corner and stays in view instead of being dropped behind the camera at once.
	# The trail keeps a little of the car's speed (the tyre throws it along) and the air stops it within
	# a second, so it streams out behind the slide rather than hanging where it was born.
	var v_local := car.global_transform.basis.inverse() * car.velocity
	var spd := v_local.length()
	var carry := v_local / maxf(spd, 0.1) if spd > 1.0 else Vector3(0, 0, 1)
	for i in _smoke.size():
		var p := _smoke[i]
		p.emitting = rear if i < 2 else front
		_puff[i].emitting = p.emitting and (sliding or _launch_t > 0.0) and not loose_surface
		if p.emitting:
			p.direction = (carry * 0.6 + Vector3(0, 0.2, 0.0)).normalized()
			p.initial_velocity_min = spd * 0.2
			p.initial_velocity_max = spd * 0.32 + 1.0
			p.damping_min = spd * 0.3 + 1.0
			p.damping_max = spd * 0.4 + 2.0
	for i in _snow.size():
		var hard := sliding or inp.brake > 0.5
		_snow[i].emitting = t.on_ground and kmh > 20.0 and (i < 2 or hard)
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


## For browser checks (window.__tougeRun.tyre_fx): what the tyre effects are doing.
func debug_state() -> Dictionary:
	var sm: Array = []
	for p in _smoke:
		sm.append([p.emitting, snappedf(p.initial_velocity_max, 0.1)])
	return {"smoke": sm, "skid": snappedf(_skid_level, 0.01), "snow": _snow.size()}


## A real slide, not ordinary cornering: the drift state machine says so and the car is clearly
## sideways at speed.
static func is_sliding(drift_state: String, slip_deg: float, kmh: float) -> bool:
	return drift_state == "DRIFTING" and absf(slip_deg) > 8.0 and kmh > 30.0


## Linear gains (low recording, mid recording, synthesized top) for engine speed and load 0..1.
## Low below ~1500 rpm, mid through the range, the synth added from 4500 rpm for the hard top end;
## off the throttle the whole note drops (engine braking is quieter than pulling).
static func engine_mix(rpm_v: float, load: float) -> Vector3:
	var to_mid := smoothstep(1500.0, 2400.0, rpm_v)
	var top := smoothstep(4500.0, 7500.0, rpm_v)
	var level := lerpf(0.18, 0.4, clampf(load, 0.0, 1.0))     # under the tyres and wind, not over everything
	return Vector3((1.0 - to_mid) * level, to_mid * level * (1.0 - 0.35 * top), top * level * 0.45)


## Throttle snapped shut at high revs: a short run of exhaust pops (the touge crackle on lift-off).
func _overrun_pops(throttle: float, delta: float) -> void:
	if _throttle_was > 0.7 and throttle < 0.15 and _rpm > 4200.0 and _pop.stream != null:
		_pops_left = randi_range(2, 4)
		_pop_t = randf_range(0.03, 0.09)
	_throttle_was = throttle
	if _pops_left <= 0:
		return
	_pop_t -= delta
	if _pop_t <= 0.0:
		_pops_left -= 1
		_pop_t = randf_range(0.06, 0.16)
		if DisplayServer.get_name() != "headless":
			_pop.pitch_scale = randf_range(0.8, 1.25)
			_pop.volume_db = linear_to_db(randf_range(0.25, 0.45))
			_pop.play()


## Water thrown off a wet road: a low, fast, thin mist behind each rear tyre (not billowing smoke).
func _make_spray() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Spray"
	p.emitting = false
	p.amount = 26
	p.lifetime = 0.45
	p.local_coords = false
	p.direction = Vector3(0, 0.25, 1.0)
	p.spread = 14.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -3.0, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.0)])
	p.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.45)
	p.mesh = quad
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.78, 0.82, 0.86)
	var g := GradientTexture2D.new()
	var gg := Gradient.new()
	gg.offsets = PackedFloat32Array([0.0, 1.0])
	gg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.gradient = gg
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = g
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Dense smoke at the tyre itself, riding with the car: the slide reads at the wheel even when the
## trail has already been left behind.
func _make_tyre_puff() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "TyrePuff"
	p.emitting = false
	p.amount = 40
	p.lifetime = 0.45
	p.local_coords = true
	p.direction = Vector3(0, 0.5, 1.0)
	p.spread = 35.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, 0.4, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.1
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(1, 1.25))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.85))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(0.75, 0.75)
	p.mesh = quad
	p.material_override = _smoke_material()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Snow lumps thrown up and back by a wheel: small white chunks that fall back under gravity.
func _make_snow_lumps() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "SnowLumps"
	p.emitting = false
	p.amount = 90
	p.lifetime = 0.7
	p.local_coords = false
	p.direction = Vector3(0, 0.75, 1.0)
	p.spread = 32.0
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 4.2
	p.gravity = Vector3(0, -9.0, 0)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = fade
	var ball := SphereMesh.new()                # small round clods, not cubes
	ball.radius = 0.045
	ball.height = 0.075
	ball.radial_segments = 6
	ball.rings = 3
	p.mesh = ball
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.93, 0.98)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # snow white in any light (lit, they caught the low sun as orange flecks)
	m.vertex_color_use_as_albedo = true      # the colour ramp fades the lumps out at the end
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Tyre noise level (linear) for a slide intensity 0..1: stays under the engine (0.5 on throttle).
static func skid_gain(level: float) -> float:
	return clampf(level, 0.0, 1.0) * 0.95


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
