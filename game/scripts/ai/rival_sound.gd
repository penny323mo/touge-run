class_name RivalSound
extends Node
## The rival's engine note as the player hears it: louder the closer it is, pitched by its own revs,
## shifted a little by closing speed. One looping player with hand-rolled distance falloff (cheaper
## and more predictable on phones than a 3D audio voice).

const AUDIO := "res://game/assets/audio/engine_mid.res"   ## recorded loop (CarFx.ENG_MID_RPM)
const PASS_AUDIO := "res://game/assets/audio/traffic/wake.res"
const CLEAR_AUDIO := "res://game/assets/audio/traffic/clear.res"
const PASS_RANGE_M := 18.0
const FULL_M := 4.0       ## at / inside this distance the note is at full level
const SILENT_M := 70.0    ## beyond this the rival cannot be heard
const PEAK_DB := -10.0    ## volume before the 2D player splits the voice across speakers
const TONE := 1.12        ## a slightly higher note than the player's engine so the two can be told apart

var rival: ArcadeCar
var listener: ArcadeCar
var stale := false
var after_flag := false
var _engine: AudioStreamPlayer2D
var _clear: AudioStreamPlayer2D
var clearance_count := 0
var _pan := 0.0
var _rpm: float = 900.0
var _has_motor := false


func _ready() -> void:
	# This lightweight 2D voice is positioned around the viewport centre.
	# Keep the manual distance model; the projected position only sets pan.
	# Only the local AI has a simulated gearbox. A remote opponent sends
	# poses, so retain its existing voice. Never request another car pack.
	var motor: AudioStreamWAV
	if rival != null and rival.is_physics_processing() and not rival.spec.transmission.is_empty():
		motor = CarFx.motor_loop(rival.spec.car_id)
		_has_motor = motor != null
		_rpm = rival.spec.idle_rpm
	_engine = _voice("Engine", AUDIO if rival != null else PASS_AUDIO, motor)
	if rival == null:
		_clear = _voice("Release", CLEAR_AUDIO)
	set_process(rival != null)
	# Headless runs have no audio device (see CarFx).
	if _engine.stream != null and DisplayServer.get_name() != "headless":
		_engine.play()


func _voice(label: String, file: String, motor: AudioStreamWAV = null) -> AudioStreamPlayer2D:
	var player := AudioStreamPlayer2D.new()
	player.name = label
	player.max_distance = 1000000.0
	# A short pass has less time than a sustained engine to register on a phone.
	player.panning_strength = 1.0 if rival != null else 1.78
	player.position = get_viewport().get_visible_rect().size * 0.5
	player.volume_db = -60.0
	if motor != null:
		player.stream = motor
	elif ResourceLoader.exists(file):
		player.stream = load(file)
	add_child(player)
	return player


func _process(delta: float) -> void:
	if rival == null or listener == null:
		return
	if stale or not rival.is_visible_in_tree():
		quiet()
		return
	var to := rival.global_position - listener.global_position
	var dist := to.length()
	_pan_towards(to.dot(listener.global_basis.x), dist, delta)
	var closing := 0.0
	if dist > 0.5:
		closing = (listener.velocity - rival.velocity).dot(to / dist)      # + = the gap is shrinking
	var kmh := rival.telemetry.speed_kmh
	var throttle := rival.input_frame.throttle
	if _has_motor:
		_rpm = CarFx.step_motor_rpm(_rpm, delta, rival.state, rival.spec)
		_engine.pitch_scale = _rpm / CarFx.MOTOR_RPM * clampf(1.0 + closing / 340.0, 0.9, 1.1)
		if rival.state.shift_left > 0.0:
			throttle *= 0.21
	else:
		_rpm = lerpf(_rpm, GearDisplay.rpm_for(kmh, false) + throttle * 350.0, 1.0 - exp(-10.0 * delta))
		_engine.pitch_scale = pitch_for(_rpm, closing)
	var sound_db := volume_db_for(dist, throttle) + near_pan_db(_pan, dist)
	_engine.volume_db = lerpf(_engine.volume_db, sound_db - (14.0 if after_flag else 0.0), 1.0 - exp(-8.0 * delta))


func quiet() -> void:
	out_of_range()
	if _clear != null and _clear.playing:
		_clear.stop()


## Dropping out of range mustn't cut off a clearance already earned.
func out_of_range() -> void:
	_engine.volume_db = -80.0
	_pan = 0.0


func _pan_towards(lateral: float, dist: float, delta: float) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	_pan = lerpf(_pan, pan_for(lateral, dist), 1.0 - exp(-13.0 * delta))
	_engine.position = viewport_size * Vector2(0.5 + _pan * 0.5, 0.5)


## A fixed pool for every traffic density. Compress the longitudinal axis
## near the door so fast cars have time to travel through the stereo field.
static func pass_pan(lateral: float, longitudinal: float) -> float:
	return 0.86 * clampf(lateral / maxf(2.35, absf(longitudinal) * 0.64), -1.0, 1.0)


func passing(delta: float, offset: Vector3, speed: float, touched := false) -> void:
	var dist := offset.length()
	var difference := listener.telemetry.forward_speed_mps - speed
	var gain := pass_gain(dist, absf(difference))
	_pan = lerpf(_pan, pass_pan(offset.x, offset.z), 1.0 - exp(-20.0 * delta))
	_engine.position = get_viewport().get_visible_rect().size * Vector2(0.5 + _pan * 0.5, 0.5)
	var approach := -offset.z * difference / maxf(0.5, dist)
	_engine.pitch_scale = clampf(1.02 + approach * 0.014, 0.75, 1.36)
	# Leave space for impacts and avoid a loud rush when following directly behind.
	gain *= (0.24 if touched else lerpf(0.38, 1.0, smoothstep(0.0, 0.56, absf(_pan))))
	_engine.volume_db = linear_to_db(maxf(gain, 0.0001))


## Latch the side at crossover. By the time we clear the rear bumper,
## the car can have vanished or the player can be turning the other way.
func confirm_pass(side: int, tight: bool, streak: int) -> void:
	if _clear == null or _clear.stream == null or after_flag or get_tree().paused:
		return
	_clear.position = get_viewport().get_visible_rect().size * Vector2(0.5 + 0.38 * signi(side), 0.5)
	_clear.volume_db = -9.5 if tight else -12.0
	_clear.pitch_scale = (1.04 if tight else 0.88) + 0.065 * clampi(streak - 1, 0, 3)
	clearance_count += 1
	if DisplayServer.get_name() != "headless":
		_clear.play()


static func pass_gain(distance_m: float, relative_mps: float) -> float:
	var proximity := 1.0 - smoothstep(2.0, PASS_RANGE_M, distance_m)
	return 0.31 * proximity * proximity * smoothstep(0.0, 11.0, relative_mps)


## A slight centre bias avoids a sudden left/right flip on a close pass.
static func pan_for(lateral_m: float, distance_m: float) -> float:
	return 0.76 * clampf(lateral_m / maxf(2.35, distance_m), -1.0, 1.0)


## The 2D player attenuates each channel when splitting a mono source.
## Compensate only for an engine passing a door, never one directly behind.
static func near_pan_db(pan: float, distance_m: float) -> float:
	return 4.5 * smoothstep(0.0, 0.6, absf(pan)) * (1.0 - smoothstep(4.0, 11.0, distance_m))


## Level of the rival's engine at a distance (m) and throttle (0..1). -60 dB = inaudible.
static func volume_db_for(distance_m: float, throttle: float) -> float:
	if distance_m >= SILENT_M:
		return -60.0
	var near := 1.0 - clampf((distance_m - FULL_M) / (SILENT_M - FULL_M), 0.0, 1.0)
	var gain := near * near * lerpf(0.45, 1.0, clampf(throttle, 0.0, 1.0))
	return maxf(PEAK_DB + linear_to_db(maxf(gain, 0.001)), -60.0)


## Playback pitch from the rival's revs, raised while closing and lowered while pulling apart.
static func pitch_for(rpm: float, closing_mps: float) -> float:
	var doppler := clampf(1.0 + closing_mps / 340.0, 0.9, 1.1)
	return clampf(rpm / CarFx.ENG_MID_RPM * TONE * doppler, 0.4, 3.8)


func _exit_tree() -> void:
	if _clear != null:
		_clear.stop()
		_clear.stream = null
	if _engine != null:
		_engine.stop()
		_engine.stream = null
