extends SceneTree
## Offline synthesis of the original sounds. Imported engine loops are handled separately.
## godot --headless --path . --script tools/bake_audio.gd  ->  game/assets/audio/*.res (AudioStreamWAV)
const RATE := 22050
const OUT := "res://game/assets/audio/"
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 8086
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save("engine", _engine(2.0), true)
	_noise(37485)                          # the first skid recipe drew its two noise buffers here; keep
	_noise(37485)                          # the sequence so every other sound bakes to the same samples
	_save("wind", _wind(2.0), true)
	_save("impact", _impact(0.35), false)
	_save("beep", _tone(0.16, 660.0), false)
	_save("go", _tone(0.5, 1320.0), false)
	_save("music", _music(), true)
	rng.seed = 4711
	_save("skid", _skid(3.0), true)
	rng.seed = 5150
	_save("pop", _pop(0.14), false)
	rng.seed = 2924
	for surface: String in ["rubber", "spray", "crunch"]:
		_save(surface, _road_bed(surface), true)
	_save("tunnel", _reflected_motor(), true)
	_save("upshift", _upshift(), false)
	_save("exit_grip", _exit_note([76, 81]), false)
	_save("exit_drift", _exit_note([69, 76, 79]), false)
	_save("exit_chain", _exit_note([76, 81, 88]), false)
	_save("stage_miss", _cadence([64, 59], 0.135, 0.30), false)
	_save("stage_pass", _cadence([64, 69, 76], 0.104, 0.36), false)
	_save("stage_award", _cadence([52, 59, 64, 68, 71, 76], 0.11, 0.66), false)
	quit()


## Exhaust pop on overrun: a sharp crack of noise over a short low thump, both dying away fast.
func _pop(secs: float) -> PackedFloat32Array:
	var n := int(secs * RATE)
	var noise := _bandpass(_noise(n), 1400.0, 0.8)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var crack := noise[i] * 3.0 * exp(-t * 55.0)
		var thump := sin(TAU * 70.0 * t) * exp(-t * 30.0)
		out[i] = tanh((crack + thump) * 1.4)
	return out


func _save(name: String, samples: PackedFloat32Array, loop: bool) -> void:
	var peak := 0.0001
	for v in samples:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i] / peak * 0.85, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	var e := ResourceSaver.save(wav, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print("audio ", name, " ", samples.size(), " samples save=", e)


## Engine note at a nominal 2400 rpm: harmonics of a 30 Hz half-order (integer cycles in 2 s => seamless
## loop), firing order emphasis on 60/120/180 Hz, soft clipping for grit. Pitch-shifted at runtime.
func _engine(secs: float) -> PackedFloat32Array:
	var n := int(secs * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var harm := {1: 0.22, 2: 1.0, 3: 0.3, 4: 0.72, 5: 0.26, 6: 0.5, 8: 0.32, 10: 0.2, 12: 0.14, 16: 0.08, 20: 0.05}
	var phase := {}
	for h: int in harm:
		phase[h] = rng.randf() * TAU
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for h: int in harm:
			v += float(harm[h]) * sin(TAU * 30.0 * h * t + float(phase[h]))
		v *= 1.0 + 0.12 * sin(TAU * 15.0 * t)                 # slight lope
		out[i] = tanh(v * 0.9) + rng.randf_range(-0.02, 0.02)
	return out


func _bandpass(src: PackedFloat32Array, freq: float, q: float) -> PackedFloat32Array:
	var w := TAU * freq / RATE
	var alpha := sin(w) / (2.0 * q)
	var b0 := alpha
	var a0 := 1.0 + alpha
	var a1 := -2.0 * cos(w)
	var a2 := 1.0 - alpha
	var out := PackedFloat32Array()
	out.resize(src.size())
	var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
	for i in src.size():
		var x := src[i]
		var y := (b0 * x - b0 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1; x1 = x; y2 = y1; y1 = y
		out[i] = y
	return out


func _noise(n: int) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(n)
	for i in n:
		a[i] = rng.randf_range(-1.0, 1.0)
	return a


## Make the buffer loop seamlessly by cross-fading its tail into its head.
func _loopable(src: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var n := src.size() - fade
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = src[i]
	for i in fade:
		var k := float(i) / fade
		out[i] = src[i] * k + src[n + i] * (1.0 - k)
	return out


## Slowly wandering value in -1..1: random targets `hz` times a second, cosine-eased between them.
func _wander(n: int, hz: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var step := maxi(int(RATE / hz), 1)
	var a := rng.randf_range(-1.0, 1.0)
	var b := rng.randf_range(-1.0, 1.0)
	for i in n:
		var k := i % step
		if k == 0 and i > 0:
			a = b
			b = rng.randf_range(-1.0, 1.0)
		var e := 0.5 - 0.5 * cos(PI * float(k) / step)
		out[i] = lerpf(a, b, e)
	return out


## Tyres sliding on asphalt. Mostly a broad, rough rubber scrub (wide noise bands whose level keeps
## shifting); on top, two screech voices with harmonics whose pitch wanders and which come and go, as
## a real tyre's stick-slip howl does. (The first recipe was two narrow noise bands: it whistled.)
func _skid(secs: float) -> PackedFloat32Array:
	var fade := 4410
	var n := int(secs * RATE) + fade
	var scrub := _bandpass(_noise(n), 560.0, 0.9)
	var grit := _bandpass(_noise(n), 2100.0, 1.2)
	var scrub_env := _wander(n, 11.0)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = scrub[i] * (0.8 + 0.2 * scrub_env[i]) + grit[i] * 0.2
	var peak := 0.0001
	for v in out:
		peak = maxf(peak, absf(v))
	for i in n:
		out[i] /= peak
	for voice: Array in [[830.0, 0.30], [1090.0, 0.20]]:
		var drift := _wander(n, 2.5)
		var jitter := _wander(n, 40.0)
		var breath := _wander(n, 3.5)
		var ph := rng.randf() * TAU
		for i in n:
			ph += TAU * float(voice[0]) * (1.0 + 0.045 * drift[i] + 0.012 * jitter[i]) / RATE
			var v := 0.0
			for h in range(1, 6):
				v += sin(ph * h) / pow(h, 1.6)
			# each voice fades in and out on its own: never a steady whistle
			out[i] += v * float(voice[1]) * clampf(0.35 + 0.9 * breath[i], 0.0, 1.0)
	return _loopable(out, fade)


func _wind(secs: float) -> PackedFloat32Array:
	var n := int(secs * RATE) + 4410
	var src := _noise(n)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		y += (src[i] - y) * 0.07          # one-pole low-pass (~250 Hz)
		out[i] = y
	return _loopable(out, 4410)


func _impact(secs: float) -> PackedFloat32Array:
	var n := int(secs * RATE)
	var src := _noise(n)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += (src[i] - y) * 0.25
		out[i] = (y * 0.8 + sin(TAU * 70.0 * t) * 0.9) * exp(-t * 16.0)
	return out


func _tone(secs: float, freq: float) -> PackedFloat32Array:
	var n := int(secs * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := minf(t / 0.008, 1.0) * minf((secs - t) / 0.05, 1.0)
		out[i] = (sin(TAU * freq * t) + 0.3 * sin(TAU * freq * 2.0 * t)) * env
	return out


## Original backing loop written for this game (no samples, no existing tune): 150 BPM, 16 bars.
## A section (bars 1-8): Am F G Em Am F G E, 16th arp. B section (bars 9-16): F G Am Am F G E E with a
## held lead line over a sparser arp and a drum fill into the repeat. Four-on-the-floor kick, off-beat
## hats, octave bass throughout.
func _music() -> PackedFloat32Array:
	var beat := 8820                       # samples per beat at 150 BPM (0.4 s)
	var n := beat * 64
	var out := PackedFloat32Array()
	out.resize(n)
	var noise := _noise(n)
	# chord roots (MIDI) and triads as semitone offsets
	var roots := [45, 41, 43, 40, 45, 41, 43, 40,  41, 43, 45, 45, 41, 43, 40, 40]
	var triads := [[0, 3, 7], [0, 4, 7], [0, 4, 7], [0, 3, 7], [0, 3, 7], [0, 4, 7], [0, 4, 7], [0, 4, 7],
		[0, 4, 7], [0, 4, 7], [0, 3, 7], [0, 3, 7], [0, 4, 7], [0, 4, 7], [0, 4, 7], [0, 4, 7]]
	# B-section lead: one note per half bar (MIDI), written for this loop
	var lead := [72, 76, 74, 79, 76, 72, 76, 81, 77, 72, 79, 74, 76, 71, 76, 80]
	var arp_pat := [0, 1, 2, 3, 2, 1, 2, 3, 0, 1, 2, 3, 4, 3, 2, 1]    # index into triad spread over two octaves
	for i in n:
		var t := float(i) / RATE
		var bar := (i / (beat * 4)) % 16
		var in_b := bar >= 8
		var in_beat := float(i % beat) / RATE                # seconds since this beat
		var beat_i := (i / beat) % 4
		var half := float(i % (beat / 2)) / RATE             # since this 8th
		var eighth := (i / (beat / 2)) % 8
		var six := float(i % (beat / 4)) / RATE              # since this 16th
		var six_i := (i / (beat / 4)) % 16
		var root: int = roots[bar]
		var tri: Array = triads[bar]
		var v := 0.0
		# kick
		var kf := 46.0 + 90.0 * exp(-in_beat * 28.0)
		v += sin(TAU * (46.0 * in_beat + 90.0 / 28.0 * (1.0 - exp(-in_beat * 28.0)))) * exp(-in_beat * 9.0) * 0.95 + kf * 0.0
		# snare on 2 and 4
		if beat_i == 1 or beat_i == 3:
			v += (noise[i] * 0.5 + sin(TAU * 190.0 * in_beat) * 0.3) * exp(-in_beat * 17.0) * 0.5
		# hat on the off-beat 8ths (differenced noise = bright)
		if eighth % 2 == 1 and i > 0:
			v += (noise[i] - noise[i - 1]) * exp(-half * 55.0) * 0.16
		# bass: 8ths, root then octave; ducks under the kick
		var bf := _hz(root - 12 + (12 if eighth % 2 == 1 else 0))
		var bass := 0.0
		for h in range(1, 6):
			bass += sin(TAU * bf * h * t) / h
		v += bass * minf(half / 0.004, 1.0) * exp(-half * 5.0) * 0.3 * (1.0 - 0.6 * exp(-in_beat * 10.0))
		# pad: soft triad
		var pad := 0.0
		for k: int in tri:
			pad += sin(TAU * _hz(root + 12 + k) * t)
		v += pad * 0.045
		# arp: 16ths over the chord, squarish
		var step: int = arp_pat[six_i]
		var note := root + 24 + int(tri[step % 3]) + 12 * (step / 3)
		var af := _hz(note)
		var arp := sin(TAU * af * t) + sin(TAU * af * 3.0 * t) / 3.0 + sin(TAU * af * 5.0 * t) / 5.0
		v += arp * minf(six / 0.003, 1.0) * exp(-six * 11.0) * (0.07 if in_b else 0.13)
		if in_b:
			# lead: soft saw with slow vibrato, one note per half bar
			var hb := beat * 2
			var lt := float(i % hb) / RATE
			var lf := _hz(int(lead[((i / hb) % 16)]))
			var vib := 0.22 * sin(TAU * 5.5 * t)          # phase vibrato (a frequency factor on t would drift)
			var ld := 0.0
			for h in range(1, 5):
				ld += sin((TAU * lf * t + vib) * h) / h
			v += ld * minf(lt / 0.02, 1.0) * exp(-lt * 1.6) * 0.11
			# fill: 16th snare hits through the last two beats before the loop point
			if bar == 15 and beat_i >= 2:
				v += noise[i] * exp(-six * 30.0) * 0.28
		out[i] = tanh(v * 1.1)
	return out


func _hz(midi: int) -> float:
	return 440.0 * pow(2.0, (midi - 69) / 12.0)


## Tyre tread rumble below the engine, with a different upper band for water
## displacement or snow. Irregular swells avoid a pitched hiss at constant speed.
func _road_bed(surface: String) -> PackedFloat32Array:
	var n := RATE * 2 + 2800
	var low := _bandpass(_noise(n), 178.0, 1.0)
	var grain := _bandpass(_noise(n), 580.0, 0.75)
	var spray := _bandpass(_noise(n), 3300.0, 0.75)
	var envelope := _bandpass(_noise(n), 13.0, 1.4)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var a := clampf(0.60 + 8.0 * envelope[i], 0.22, 1.0)
		match surface:
			"rubber": out[i] = low[i] * 1.9 + grain[i] * (0.52 + 0.25 * a) + 0.08 * spray[i]
			"spray": out[i] = low[i] * 0.65 + grain[i] * 0.75 + spray[i] * (0.24 + 0.55 * a)
			"crunch": out[i] = low[i] * 1.3 + (grain[i] + 0.18 * spray[i]) * a * a * 2.2
	return _loopable(out, 2800)


## Bake a diffuse tail from the existing synthesized motor, pitched with RPM.
## No run-time convolution, audio bus routing or delayed browser feedback.
func _reflected_motor() -> PackedFloat32Array:
	var dry := _engine(2.0)
	var n := dry.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for ms: int in [17, 29, 43, 63, 88, 117, 144, 193, 228]:
		var delay := roundi(ms * 0.001 * RATE)
		var gain := exp(-ms / 135.0)
		for i in n:
			out[i] += dry[posmod(i - delay, n)] * gain
	var space := _bandpass(out, 240.0, 0.82)
	return _loopable(space, 1024)


func _upshift() -> PackedFloat32Array:
	var sound := _bandpass(_noise(int(RATE * 0.155)), 750.0, 0.72)
	for i in sound.size():
		var t := float(i) / RATE
		var seat := sin(TAU * (135.0 - 345.0 * t) * t) * exp(-34.0 * t)
		var snap := sound[i] * (0.9 * exp(-100.0 * t) + 0.3 * exp(-64.0 * absf(t - 0.036)))
		sound[i] = (seat + snap) * smoothstep(0.0, 0.002, t)
	return sound


## Original damped, struck partials. A short mechanical attack opens into two
## rising notes on a clean line, three for a slide or a milestone.
func _exit_note(notes: Array) -> PackedFloat32Array:
	var sound := _bandpass(_noise(int(RATE * 0.55)), 1200.0, 0.82)
	for i in sound.size():
		var t := float(i) / RATE
		var value := sound[i] * (0.35 * exp(-58.0 * t) + 0.12 * exp(-28.0 * absf(t - 0.07)))
		value += 0.31 * sin(TAU * (155.0 - 175.0 * t) * t) * exp(-15.0 * t)
		for j in notes.size():
			var u := t - j * 0.077
			if u <= 0.0:
				continue
			var phase := TAU * _hz(notes[j]) * u
			var tone := sin(phase) + 0.24 * sin(phase * 2.004) + 0.07 * sin(phase * 3.86)
			var decay := 11.5 if j == notes.size() - 1 else 19.0
			value += tone * smoothstep(0.0, 0.005, u) * exp(-decay * u)
		sound[i] = value * smoothstep(0.0, 0.003, t) * (1.0 - smoothstep(0.39, 0.55, t))
	return sound


## An original, pitched steel attack and a low resonant tail. The last tone
## of the badge cadence settles into the same harmony as the exit cues.
func _cadence(notes: Array, step: float, tail: float) -> PackedFloat32Array:
	var secs := step * (notes.size() - 1) + tail
	var out := PackedFloat32Array()
	out.resize(roundi(secs * RATE))
	for i in out.size():
		var t := float(i) / RATE
		var sum := 0.0
		for j in notes.size():
			var u := t - j * step
			if u <= 0:
				break
			var phase := TAU * _hz(notes[j]) * u
			var body := sin(phase) + 0.29 * sin(2.002 * phase) + 0.12 * sin(3.001 * phase)
			var tap := (0.24 * sin(4.13 * phase) + 0.13 * sin(5.74 * phase)) * exp(-41 * u)
			var hold := 4.0 / tail if j == notes.size() - 1 else 8.5
			sum += smoothstep(0.0, 0.003, u) * (body * exp(-hold * u) + tap)
		out[i] = sum * (1.0 - smoothstep(secs - 0.085, secs, t))
	return out
