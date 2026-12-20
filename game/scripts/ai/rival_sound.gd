class_name RivalSound
extends Node
## The rival's engine note as the player hears it: louder the closer it is, pitched by its own revs,
## shifted a little by closing speed. One looping player with hand-rolled distance falloff (cheaper
## and more predictable on phones than a 3D audio voice).

const AUDIO := "res://game/assets/audio/engine_mid.res"   ## recorded loop (CarFx.ENG_MID_RPM)
const PASS_AUDIO := "res://game/assets/audio/rubber.res"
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
var _pan := 0.0
var _rpm: float = 900.0


func _ready() -> void:
	# This lightweight 2D voice is positioned around the viewport centre.
	# Keep the manual distance model; the projected position only sets pan.
	_engine = AudioStreamPlayer2D.new()
	_engine.max_distance = 1000000.0
	_engine.panning_strength = 1.0
	_engine.position = get_viewport().get_visible_rect().size * 0.5
	_engine.name = "Engine"
	var file := AUDIO if rival != null else PASS_AUDIO
	if ResourceLoader.exists(file):
		_engine.stream = load(file)
	set_process(rival != null)
	_engine.volume_db = -60.0
	add_child(_engine)
	# Headless runs have no audio device (see CarFx).
	if _engine.stream != null and DisplayServer.get_name() != "headless":
		_engine.play()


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
	_rpm = lerpf(_rpm, GearDisplay.rpm_for(kmh, false) + throttle * 350.0, 1.0 - exp(-10.0 * delta))
	_engine.pitch_scale = pitch_for(_rpm, closing)
	var sound_db := volume_db_for(dist, throttle) + near_pan_db(_pan, dist)
	_engine.volume_db = lerpf(_engine.volume_db, sound_db - (14.0 if after_flag else 0.0), 1.0 - exp(-8.0 * delta))


func quiet() -> void:
	_engine.volume_db = -80.0
	_pan = 0.0


func _pan_towards(lateral: float, dist: float, delta: float) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	_pan = lerpf(_pan, pan_for(lateral, dist), 1.0 - exp(-13.0 * delta))
	_engine.position = viewport_size * Vector2(0.5 + _pan * 0.5, 0.5)


## One shared tyre voice for traffic. Relative speed sets the level, radial
## speed sets the pitch. The tyre texture dies away at both ends of a pass.
func passing(delta: float, offset: Vector3, speed: float) -> void:
	var dist := offset.length()
	var difference := listener.telemetry.forward_speed_mps - speed
	var gain := pass_gain(dist, absf(difference))
	_pan_towards(offset.x, dist, delta)
	var approach := -offset.z * difference / maxf(0.5, dist)
	_engine.pitch_scale = clampf(1.2 + approach * 0.011, 0.85, 1.65)
	_engine.volume_db = linear_to_db(maxf(gain, 0.0001))


static func pass_gain(distance_m: float, relative_mps: float) -> float:
	var proximity := 1.0 - smoothstep(2.0, PASS_RANGE_M, distance_m)
	return 0.38 * proximity * proximity * smoothstep(0.0, 13.0, relative_mps)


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
	if _engine != null:
		_engine.stop()
		_engine.stream = null
