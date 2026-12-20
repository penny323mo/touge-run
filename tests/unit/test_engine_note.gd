extends TestCase


func test_engine_resources_are_bound_to_their_own_cars() -> void:
	var heard := {}
	for id: String in ["muscle", "hyper", "sedan", "pod", "liner", "coupe"]:
		var path := "res://game/assets/audio/motors/" + id + ".res"
		check(ResourceLoader.exists(path), id + " has a separate combustion loop")
		if not ResourceLoader.exists(path):
			continue
		var loop := load(path) as AudioStreamWAV
		check(loop != null and not loop.stereo and loop.mix_rate == 24000, id + " mono PCM at 24 kHz")
		check(loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.loop_begin == 0, id + " starts at zero")
		check(loop.data.size() == 2 * loop.loop_end and loop.loop_end == 38400, id + " has 40 full cycles")
		check(FileAccess.get_file_as_bytes(path).size() <= 96 * 1024, id + " local download cost")
		var pcm := loop.data
		var sum := 0
		var peak := 0
		for offset in range(0, pcm.size(), 2):
			var v := pcm.decode_s16(offset)
			peak = maxi(peak, absi(v))
			sum += v
		check(peak < 30000 and peak > 8000 and absi(sum) < loop.loop_end, id + " level and DC")
		check(absi(pcm.decode_s16(0) - pcm.decode_s16(pcm.size() - 2)) < 5899, id + " seam")
		var key := hash(pcm)
		check(not heard.has(key), id + " distinct pressure trace")
		heard[key] = 1


func test_original_drivetrains_and_unknown_ids_retain_their_fallback() -> void:
	for id: String in ["gt", "tofu", "proto_a", "", "../../unknown"]:
		check(CarFx.motor_loop(id) == null, id + " uses original recordings")
	for id: String in CarFx.MOTOR_CARS:
		var a := CarFx.motor_loop(id)
		check(a != null and a.resource_path.ends_with("/" + id + ".res"), id + " loads its own loop")
	var last := Vector3.ZERO
	for rpm in range(900, 8250, 50):
		var open := CarFx.engine_mix(float(rpm), 1.0, true)
		var off := CarFx.engine_mix(float(rpm), 0.0, true)
		check(open.z > off.z and open.z <= 0.4 and off.z > 0, "pressure changes with load")
		check(open.x >= 0 and open.y >= 0 and open.x + open.y + open.z < 0.61, "gain stays bounded")
		if rpm > 900:
			check(last.distance_to(open) < 0.04, "smooth changes across " + str(rpm))
		last = open
