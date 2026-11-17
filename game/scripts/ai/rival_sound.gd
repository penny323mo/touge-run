class_name RivalSound
extends Node
## The rival's engine note as the player hears it: louder the closer it is, pitched by its own revs,
## shifted a little by closing speed. One looping player with hand-rolled distance falloff (cheaper
## and more predictable on phones than a 3D audio voice).

const AUDIO := "res://game/assets/audio/engine_mid.res"   ## recorded loop (CarFx.ENG_MID_RPM)
const FULL_M := 4.0       ## at / inside this distance the note is at full level
const SILENT_M := 70.0    ## beyond this the rival cannot be heard
const PEAK_DB := -10.0    ## full level, on throttle: under the player's own engine (-6 dB)
const TONE := 1.12        ## a slightly higher note than the player's engine so the two can be told apart

var rival: ArcadeCar
var listener: ArcadeCar
var _engine: AudioStreamPlayer
var _rpm: float = 900.0


func _ready() -> void:
	_engine = AudioStreamPlayer.new()
	_engine.name = "Engine"
	if ResourceLoader.exists(AUDIO):
		_engine.stream = load(AUDIO)
	_engine.volume_db = -60.0
	add_child(_engine)
	# Headless runs have no audio device (see CarFx).
	if _engine.stream != null and DisplayServer.get_name() != "headless":
		_engine.play()


func _process(delta: float) -> void:
	if rival == null or listener == null:
		return
	var to := rival.global_position - listener.global_position
	var dist := to.length()
	var closing := 0.0
	if dist > 0.5:
		closing = (listener.velocity - rival.velocity).dot(to / dist)      # + = the gap is shrinking
	var kmh := rival.telemetry.speed_kmh
	var throttle := rival.input_frame.throttle
	_rpm = lerpf(_rpm, GearDisplay.rpm_for(kmh, false) + throttle * 350.0, 1.0 - exp(-10.0 * delta))
	_engine.pitch_scale = pitch_for(_rpm, closing)
	_engine.volume_db = lerpf(_engine.volume_db, volume_db_for(dist, throttle), 1.0 - exp(-8.0 * delta))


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
