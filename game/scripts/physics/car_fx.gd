class_name CarFx
extends Node3D
## Feel layer for the car: engine / tyre / wind / impact audio, tyre smoke and snow spray.
## Engine: two recorded loops crossfaded by revs (idle-ish and mid-range, pitched from their measured
## firing frequency) plus a baked combustion loop. Overrun pops when the throttle is
## snapped shut at high revs. Tyres: a recorded squeal on tarmac, the synthesized scrub on snow.
## Reads the car's state only; never affects handling. Add as a child of the ArcadeCar.

const AUDIO := "res://game/assets/audio/"
const MOTOR_CARS := ["coupe", "muscle", "sedan", "hyper", "pod", "liner",
	"sprint", "roadster", "apex", "vector", "kart", "formula", "grandprix", "moto"]
const MOTOR_RPM := 3000.0
var _engine_note := "original"
var _competition := false
var _mechanical_ratio := 1.0

var car: ArcadeCar
var _engine: AudioStreamPlayer          ## original top layer or selected car exhaust
var _eng_low: AudioStreamPlayer         ## recorded loop around ENG_LOW_RPM
var _eng_mid: AudioStreamPlayer         ## recorded loop around ENG_MID_RPM
var _pop: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _impact: AudioStreamPlayer
var _surface: AudioStreamPlayer
var _echo: AudioStreamPlayer
var _shift: AudioStreamPlayer
var _exit_notes: Array[AudioStreamPlayer] = []
var _gear := 1
var _shift_hold := 0.0
var _echo_mix := 0.0
var _rubber_gain := 0.0
var _exit_sounds := 0
var after_flag := false
var _vehicle_gain := 1.0
var has_tunnels := false
var in_tunnel := false
var _smoke: Array[CPUParticles3D] = []    ## one per tyre, rear axle first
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
var spray_enabled := true
## Throttle held on the start line while the car is locked (0..1): free-revs the engine note.
var rev_throttle: float = 0.0
var _launch_t: float = 0.0
## Rubber marks left on the road by the rear tyres while they slide (drawn in world space).
var marks_enabled: bool = true
var _trails: Array[SkidTrail] = []
var _rear_x := PackedFloat32Array()
var _marks: MeshInstance3D
var _marks_mesh: ImmediateMesh
const MARK_TINT := Color(0.03, 0.03, 0.035, 0.62)
const MARK_TINT_LOOSE := Color(0.32, 0.36, 0.42, 0.5)      ## on snow: packed, greyer snow rather than rubber


func _ready() -> void:
	car = get_parent() as ArcadeCar
	var pressure := motor_loop(car.spec.car_id)
	if pressure != null:
		_engine_note = car.spec.car_id
	_engine = _player("engine", true, pressure)
	_eng_low = _player("engine_low", true)
	_eng_mid = _player("engine_mid", true)
	_pop = _player("pop", false)
	# tarmac: the recorded squeal; snow: the synthesized scrub (a squeal on snow sounds wrong)
	_skid = _player("skid" if loose_surface else "skid_rec", true)
	_wind = _player("wind", true)
	_impact = _player("impact", false)
	_surface = _player("crunch" if loose_surface else ("spray" if wet_surface else "rubber"), true)
	if has_tunnels:
		_echo = _player("tunnel", true)
	_shift = _player("upshift", false)
	_competition = not car.spec.transmission.is_empty()
	if _competition:
		_rpm = car.spec.idle_rpm
		# Keep the shared mechanical bed moving at high rpm. The dedicated
		# pressure loop always runs at full crank speed, even on the bike.
		_mechanical_ratio = 0.5 if car.spec.redline_rpm > 10000.0 else 1.0
		car.was_reset.connect(_reset_motor)
	for note: String in ["exit_grip", "exit_drift", "exit_chain"]:
		_exit_notes.append(_player(note, false))
	car.wall_hit.connect(_on_wall_hit)
	_sparks = _make_sparks()
	add_child(_sparks)
	var sides := [0.0] if car.spec.two_wheeler else [-1.0, 1.0]
	for front: bool in [false, true]:
		var hx := car.spec.width * 0.5 - 0.15
		if CarCatalog.class_id(car.spec.car_id) != "classic":
			# Single-seaters use different front/rear track widths. Read the
			# resting hub offsets before the bike starts to lean.
			var hub := car.get_node_or_null("Visual/Wheels/FL" if front else "Visual/Wheels/RL") as Node3D
			if hub != null:
				hx = absf(hub.position.x)
		for sx: float in sides:
			var pos := Vector3(sx * hx, 0.12, car.spec.wheelbase * 0.5 * (-1.0 if front else 1.0))
			if not front:
				_rear_x.append(pos.x)
				var strip := SkidTrail.new()
				if car.spec.two_wheeler:
					strip.half_width = 0.075
				_trails.append(strip)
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


## Optional data lives in the same content pack as the car. If a pack
## lacks the new sound, the original engine is still available.
static func motor_loop(id: String) -> AudioStreamWAV:
	if id not in MOTOR_CARS:
		return null
	var path := AUDIO + "motors/" + id + ".res"
	if not ResourceLoader.exists(path):
		return null
	var loop := load(path) as AudioStreamWAV
	if loop == null or loop.mix_rate != 24000 or loop.stereo or loop.format != AudioStreamWAV.FORMAT_16_BITS:
		return null
	if loop.loop_mode != AudioStreamWAV.LOOP_FORWARD or loop.loop_begin != 0 or loop.loop_end != 38400:
		return null
	if not is_equal_approx(loop.get_length(), 1.6):
		return null
	return loop


func _player(name: String, autoplay: bool, custom: AudioStream = null) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = name.capitalize()
	if custom != null:
		p.stream = custom
	elif ResourceLoader.exists(AUDIO + name + ".res"):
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
	p.spread = 22.0 if loose_surface else 9.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0, 0.45, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.85
	p.scale_amount_max = 1.15
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.22 if loose_surface else 0.49))
	grow.add_point(Vector2(0.25, 0.7 if loose_surface else 0.95))
	grow.add_point(Vector2(1, 1.9))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.0)])
	p.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.6) if loose_surface else Vector2(2.10, 1.82)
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
	_smoke_mat.set_shader_parameter("wake", 0.0 if loose_surface or wet_surface else 1.0)
	_smoke_mat.set_shader_parameter("shade", 0.18 if loose_surface else 0.38)
	_smoke_mat.set_shader_parameter("max_alpha", 0.85 if not loose_surface else 0.45)    # powder: thinner, or a slide is a whiteout
	# rubber smoke is a slightly warm grey-white, not pure white; powder snow is blue-white
	_smoke_mat.set_shader_parameter("tint", Color(0.97, 0.98, 1.0) if loose_surface else Color(0.88, 0.88, 0.87))
	return _smoke_mat


## Only the contact patch makes road noise. Load is lateral acceleration
## divided by available grip. Scrub gives way to the existing tyre squeal.
static func road_gain(kmh: float, load: float, sliding: float, grounded: bool) -> float:
	if not grounded:
		return 0.0
	var tread := smoothstep(4.0, 70.0, kmh) * (0.057 + 0.105 * smoothstep(0.18, 0.95, load))
	return tread * (1.0 - 0.65 * clampf(sliding, 0.0, 1.0))


func _road_sound(dt: float, t: CarTelemetry, throttle: float) -> float:
	var speed := t.speed_kmh
	var load := absf(t.yaw_rate * t.forward_speed_mps) / maxf(1.0, car.spec.max_lateral_accel)
	var target := road_gain(speed, load, _skid_level, t.on_ground)
	_echo_mix = move_toward(_echo_mix, 1.0 if in_tunnel else 0.0, dt * 3.5)
	if wet_surface:
		target *= lerpf(1.18, 0.4, _echo_mix)
	_rubber_gain = lerpf(_rubber_gain, target, 1.0 - exp(-13.0 * dt))
	_surface.volume_db = linear_to_db(maxf(_rubber_gain * _vehicle_gain, 0.0001))
	_surface.pitch_scale = 0.69 + 0.59 * smoothstep(0.0, 165.0, speed)
	if _echo != null:
		var send := _echo_mix * (0.13 + 0.18 * throttle) * smoothstep(3.0, 35.0, speed)
		_echo.volume_db = linear_to_db(maxf(send * _vehicle_gain, 0.0001))
		_echo.pitch_scale = clampf(_rpm * _mechanical_ratio / 2400.0, 0.4, 4.0 if _competition else 3.6)
	if _competition:
		return _transmission_sound(dt, t, throttle)
	# A single short transmission cut under load. Hysteresis prevents chatter
	# when speed hovers on a gear boundary. No change to the simulated car.
	_shift_hold = maxf(0.0, _shift_hold - dt)
	var gear := GearDisplay.gear_for(speed)
	if gear == _gear + 1 and throttle >= 0.65 and t.forward_speed_mps > 0 and t.on_ground and _shift_hold <= 0.0:
		_shift_hold = 0.48
		if _shift.stream != null and DisplayServer.get_name() != "headless":
			_shift.volume_db = -16.5
			_shift.pitch_scale = 0.94 + 0.035 * gear
			_shift.play()
	if gear > _gear or speed < GearDisplay.TOP_KMH[_gear - 1] - 2.0:
		_gear = gear
	return 1.0 - 0.44 * smoothstep(0.36, 0.46, _shift_hold)


## The simulated gearbox already has hysteresis. Only a loaded, adjacent
## forward shift earns a click. A jump to another gear on recovery does not.
func _transmission_sound(dt: float, t: CarTelemetry, throttle: float) -> float:
	var state := car.state
	var loaded := throttle >= 0.65 and t.forward_speed_mps > 0.0 and t.on_ground and not after_flag
	if state.gear != _gear:
		_shift_hold = 0.0
		if _gear > 0 and state.gear == _gear + 1 and state.shift_left > 0.0 and loaded:
			_shift_hold = state.shift_left
			_shift.pitch_scale = 0.83 + 0.026 * state.gear + (0.13 - car.spec.shift_time) * 3.0
			_shift.volume_db = -16.5
			if _shift.stream != null and DisplayServer.get_name() != "headless":
				_shift.play()
		_gear = state.gear
	else:
		_shift_hold = minf(state.shift_left, maxf(0.0, _shift_hold - dt)) if loaded else 0.0
	return 0.46 if _shift_hold > 0.0 else 1.0


func _reset_motor() -> void:
	_rpm = car.spec.idle_rpm
	_gear = 1
	_shift_hold = 0.0
	_shift.stop()
	_throttle_was = 0.0
	_pops_left = 0
	_pop.stop()
	_skid_level = 0.0
	_rubber_gain = 0.0


func reward_exit(flow: CornerFlow) -> void:
	var milestone := flow.chain % 3 == 0
	var note := _exit_notes[2 if milestone else (1 if flow.drift else 0)]
	if note.stream == null or DisplayServer.get_name() == "headless":
		return
	note.volume_db = -11.0 if milestone else -11.8
	note.play()
	_exit_sounds += 1


func clear_exit() -> void:
	for p in _exit_notes:
		p.stop()
	_exit_sounds = 0
	_shift.stop()
	_gear = 1
	_shift_hold = 0.0


static func brake_squeal(brake: float, kmh: float, computer_stop: bool) -> float:
	return 0.0 if computer_stop else brake * clampf((kmh - 40.0) / 80.0, 0.0, 0.6)


func _process(delta: float) -> void:
	if car == null:
		return
	var t := car.telemetry
	var kmh := t.speed_kmh
	var inp := car.input_frame
	var load := maxf(inp.throttle, rev_throttle)
	if _competition:
		_rpm = step_motor_rpm(_rpm, delta, car.state, car.spec, rev_throttle)
		if car.state.gear < 0:
			load = inp.brake   # brake drives reverse
	else:
		var reverse := t.forward_speed_mps < -0.5
		_rpm = lerpf(_rpm, maxf(GearDisplay.rpm_for(kmh, reverse) + inp.throttle * 350.0, free_rev_rpm(rev_throttle)), 1.0 - exp(-10.0 * delta))
	_vehicle_gain = lerpf(_vehicle_gain, 0.24 if after_flag else 1.0, 1.0 - exp(-18.0 * delta))
	var voiced := _engine_note != "original"
	var bed_rpm := _rpm * _mechanical_ratio
	var mix := engine_mix(bed_rpm, load, voiced) * _vehicle_gain * _road_sound(delta, t, load)
	if _competition and voiced:
		mix *= Vector3(0.72, 0.63, 1.07)
	mix *= 1.0 - 0.45 * clampf(_skid_level * 1.5, 0.0, 1.0)   # the squeal comes through
	# A 43 ms sequential cut needs a faster attack than the classic crossfade.
	var fade := (62.0 if _shift_hold > 0.0 else 14.0) if _competition else 8.0
	var k := 1.0 - exp(-fade * delta)
	_eng_low.pitch_scale = clampf(bed_rpm / ENG_LOW_RPM, 0.5, 2.4)
	_eng_mid.pitch_scale = clampf(bed_rpm / ENG_MID_RPM, 0.45, 3.6 if _competition else 3.2)
	_engine.pitch_scale = clampf(_rpm / MOTOR_RPM, 0.29, 5.0 if _competition else 3.0) if voiced else clampf(bed_rpm / 2400.0, 0.4, 3.6)
	_eng_low.volume_db = lerpf(_eng_low.volume_db, linear_to_db(maxf(mix.x, 0.0001)), k)
	_eng_mid.volume_db = lerpf(_eng_mid.volume_db, linear_to_db(maxf(mix.y, 0.0001)), k)
	_engine.volume_db = lerpf(_engine.volume_db, linear_to_db(maxf(mix.z, 0.0001)), k)
	_overrun_pops(inp.throttle, delta)
	# Tyres squeal only in a real slide (or a hard stop at speed): ordinary cornering is quiet.
	var sliding := is_sliding(t.drift_state, t.slip_angle_deg, kmh) and t.on_ground
	var slip := clampf((absf(t.slip_angle_deg) - 7.0) / 18.0, 0.0, 1.0) if sliding else 0.0
	var braking := brake_squeal(inp.brake, kmh, after_flag)
	var target := maxf(slip, braking) * clampf(kmh / 50.0, 0.0, 1.0) if t.on_ground else 0.0
	# quick to come in, slower to die away: a slide that ends does not cut the sound off
	_skid_level = lerpf(_skid_level, target, 1.0 - exp(-(12.0 if target > _skid_level else 5.0) * delta))
	_skid.volume_db = linear_to_db(maxf(skid_gain(_skid_level) * _vehicle_gain, 0.0001))
	_skid.pitch_scale = skid_pitch(_skid_level, kmh)
	_wind.volume_db = linear_to_db(maxf(pow(clampf(kmh / 190.0, 0.0, 1.0), 1.6) * 0.5 * _vehicle_gain * (1.0 - 0.72 * _echo_mix), 0.0001))
	_wind.pitch_scale = 0.8 + 0.5 * clampf(kmh / 190.0, 0.0, 1.0)
	_launch_t = maxf(0.0, _launch_t - delta)
	# smoke only from a tyre that is actually sliding (or snow being kicked up); a wet road throws a
	# thin water mist instead (its own emitter), never smoke
	var rear := t.on_ground and not wet_surface and (sliding or (loose_surface and kmh > 25.0) or _launch_t > 0.0)
	for sp in _spray:
		sp.visible = spray_enabled
		sp.emitting = spray_enabled and t.on_ground and wet_surface and kmh > spray_from_kmh()
		if sp.emitting:
			var speed := smoothstep(spray_from_kmh(), 145.0, kmh)
			sp.scale_amount_min = 0.52 + speed * 0.56
			sp.scale_amount_max = 0.95 + speed * 1.25
			# Retain some forward velocity so the spray forms a wake instead of
			# isolated rows of drops as the car runs away from them.
			var carry_mps := absf(car.state.v_fwd) * 0.36
			var jet := Vector3(signf(sp.position.x) * (1.7 + speed), 1.2 + speed * 0.64, -carry_mps)
			sp.direction = jet.normalized()
			sp.initial_velocity_min = jet.length() * 0.55
			sp.initial_velocity_max = jet.length()
	# the fronts only in a real slide (all four tyres sideways), or kicking up snow
	var front := t.on_ground and not wet_surface and sliding and kmh > 35.0 and absf(t.slip_angle_deg) > 12.0
	# Smoke leaves the tyre with most of the car's speed and is slowed by the air: the cloud trails the
	# car through the corner and stays in view instead of being dropped behind the camera at once.
	# The trail keeps a little of the car's speed (the tyre throws it along) and the air stops it within
	# a second, so it streams out behind the slide rather than hanging where it was born.
	var v_local := car.global_transform.basis.inverse() * car.velocity
	var spd := v_local.length()
	var carry := v_local / maxf(spd, 0.1) if spd > 1.0 else Vector3(0, 0, 1)
	for i in _smoke.size():
		var p := _smoke[i]
		p.emitting = rear if i < _trails.size() else front
		_puff[i].emitting = p.emitting and (sliding or _launch_t > 0.0) and not loose_surface
		if p.emitting:
			# Rubber leaves as a low wake. Keep loose powder higher and shorter.
			p.direction = (carry * 0.6 + Vector3.UP * (0.2 if loose_surface else 0.07)).normalized()
			p.initial_velocity_min = spd * (0.2 if loose_surface else 0.36)
			p.initial_velocity_max = spd * (0.32 if loose_surface else 0.53) + 1.0
			p.damping_min = spd * 0.3 + 1.0
			p.damping_max = spd * 0.4 + 2.0
	for i in _snow.size():
		var hard := sliding or inp.brake > 0.5
		_snow[i].emitting = t.on_ground and kmh > 20.0 and (i < _trails.size() or hard)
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
	var changed := false
	for i in _trails.size():
		var wheel := xf * Vector3(_rear_x[i], 0.035, car.spec.wheelbase * 0.5)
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


## The real skid material on a temporary triangle. No tyre trail is recorded.
func prime_skid_material() -> void:
	var at := car.global_position
	_marks_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_marks_mesh.surface_set_color(Color.TRANSPARENT)
	_marks_mesh.surface_add_vertex(at)
	_marks_mesh.surface_add_vertex(at + Vector3.RIGHT)
	_marks_mesh.surface_add_vertex(at + Vector3.BACK)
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
	return {"engine_note": _engine_note, "rpm": roundi(_rpm), "surface": _surface.name,
		"vehicle_gain": snappedf(_vehicle_gain, 0.01), "road_gain": snappedf(_rubber_gain, 0.001),
		"tunnel_send": snappedf(_echo_mix, 0.01), "exit_sounds": _exit_sounds, "smoke": sm, "skid": snappedf(_skid_level, 0.01), "snow": _snow.size(),
		"spray": not _spray.is_empty() and _spray[0].emitting}


## A real slide, not ordinary cornering: the drift state machine says so and the car is clearly
## sideways at speed.
static func is_sliding(drift_state: String, slip_deg: float, kmh: float) -> bool:
	return drift_state == "DRIFTING" and absf(slip_deg) > 8.0 and kmh > 30.0


## Linear gains for the low recording, mid recording and third player. The
## original synth enters above 4500 rpm. Voiced cars use that player across
## the rev range. Off the throttle the whole note drops.
static func engine_mix(rpm_v: float, load: float, voiced: bool = false) -> Vector3:
	var to_mid := smoothstep(1500.0, 2400.0, rpm_v)
	var top := smoothstep(4500.0, 7500.0, rpm_v)
	var level := lerpf(0.18, 0.4, clampf(load, 0.0, 1.0))     # under the tyres and wind, not over everything
	if voiced:
		# The pressure loops are calibrated at 0.315 RMS. At idle keep
		# the close mechanical sound. Open the exhaust under load.
		var pedal := clampf(load, 0.0, 1.0)
		var low := (1.0 - to_mid) * (0.78 - 0.10 * pedal)
		var mid := to_mid * (0.68 - 0.08 * pedal - 0.04 * top)
		return Vector3(low, mid, 0.57 + 0.13 * pedal + 0.095 * top) * level
	return Vector3((1.0 - to_mid) * level, to_mid * level * (1.0 - 0.35 * top), top * level * 0.45)


## Throttle snapped shut at high revs: a short run of exhaust pops (the touge crackle on lift-off).
func _overrun_pops(throttle: float, delta: float) -> void:
	if after_flag or (_competition and (car.state.gear < 1 or car.state.v_fwd <= CarDynamics.STOP_SPEED)):
		_throttle_was = 0.0
		_pops_left = 0
		return
	var threshold := 0.56 * car.spec.redline_rpm if _competition else 4200.0
	if _throttle_was > 0.7 and throttle < 0.15 and _rpm > threshold and _pop.stream != null:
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
	p.amount = 38
	p.lifetime = 0.31
	p.local_coords = false
	p.direction = Vector3(0, 0.25, 1.0)
	p.spread = 9.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -3.0, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.44))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.23), Color(1, 1, 1, 0.0)])
	p.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(1.29, 0.72)
	p.mesh = quad
	# Reuse the filtered, irregular particle mask with a cooler mist colour.
	var m := _smoke_material().duplicate() as ShaderMaterial
	m.set_shader_parameter("tint", Color(0.75, 0.83, 0.93))
	m.set_shader_parameter("shade", 0.19)
	m.set_shader_parameter("max_alpha", 0.17)
	m.set_shader_parameter("wake", 0.88)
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
	ball.radius = 0.032
	ball.height = 0.055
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


## Follow the actual crank on the player and simulated rival. Settle 95%
## of a gear change during its own torque interruption.
static func step_motor_rpm(previous: float, delta: float, state: CarState, spec: CarSpec, line_throttle := 0.0) -> float:
	var target := maxf(spec.idle_rpm, state.rpm)
	if line_throttle > 0.0:
		target = maxf(target, free_rev_rpm(line_throttle, spec))
	var rate := 3.0 / spec.shift_time if state.shift_left > 0.0 and spec.shift_time > 0.0 else 24.0
	return lerpf(previous, target, 1.0 - exp(-rate * delta))


## Engine speed while free-revving on the line: idle at no throttle, near the limiter at full.
static func free_rev_rpm(throttle: float, spec: CarSpec = null) -> float:
	if spec != null and not spec.transmission.is_empty():
		return 0.0 if throttle <= 0.0 else lerpf(spec.idle_rpm, 0.85 * spec.redline_rpm, clampf(throttle, 0.0, 1.0))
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
	if impact_speed > 2.5:
		var point := _contact_point()
		if car.spec.two_wheeler:
			# A metal footpeg scrapes the rail below the rider, even when the
			# wall solver reports a contact on the top edge of the body proxy.
			var local := car.to_local(point)
			local.y = clampf(local.y, 0.14, 0.32)
			_sparks.global_position = car.to_global(local)
			_sparks.amount = 4 + int(minf(impact_speed, 14.0) * 1.4)
		else:
			_sparks.global_position = point + Vector3.UP * 0.15
			_sparks.amount = 6 + int(clampf(impact_speed, 0.0, 14.0) * 2.8)
		_sparks.restart()
	if _impact.stream == null or DisplayServer.get_name() == "headless":
		return
	_impact.volume_db = linear_to_db(lerpf(0.055, 0.84, smoothstep(0.5, 14.0, impact_speed)))
	_impact.pitch_scale = lerpf(1.2, 0.87, smoothstep(1.0, 13.0, impact_speed))
	_impact.play()


## Stop the looping players when the car leaves the tree; otherwise the audio server keeps their
## playbacks (and streams) alive past scene changes and reports them as leaked at exit.
func _exit_tree() -> void:
	for p: AudioStreamPlayer in [_engine, _eng_low, _eng_mid, _pop, _skid, _wind, _impact, _surface, _echo, _shift] + _exit_notes:
		if p != null:
			p.stop()
			p.stream = null
