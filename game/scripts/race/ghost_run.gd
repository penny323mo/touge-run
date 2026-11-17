class_name GhostRun
extends RefCounted
## A recorded run: car position + heading sampled at a fixed rate of race time, for replay as a
## ghost car. Pure data + interpolation; persisted per track/direction/car next to the best time.

const RATE_HZ := 10.0
const STRIDE := 4                 ## x, y, z, heading (rad)
const MAX_SAMPLES := 6000         ## 10 minutes

var data: PackedFloat32Array = PackedFloat32Array()


func clear() -> void:
	data.clear()


func count() -> int:
	return data.size() / STRIDE


func duration() -> float:
	return maxf(count() - 1, 0) / RATE_HZ


## Call every frame with race time; stores a sample each 1/RATE_HZ s.
func record(t: float, pos: Vector3, heading: float) -> void:
	while t * RATE_HZ >= float(count()) - 0.001 and count() < MAX_SAMPLES:
		data.append(pos.x)
		data.append(pos.y)
		data.append(pos.z)
		data.append(heading)


## Interpolated pose at race time t: {"pos": Vector3, "heading": float}. Clamps to the ends.
func sample(t: float) -> Dictionary:
	var n := count()
	if n == 0:
		return {}
	var f := clampf(t * RATE_HZ, 0.0, float(n - 1))
	var i := mini(int(f), n - 1)
	var j := mini(i + 1, n - 1)
	var k := f - float(i)
	var a := Vector3(data[i * STRIDE], data[i * STRIDE + 1], data[i * STRIDE + 2])
	var b := Vector3(data[j * STRIDE], data[j * STRIDE + 1], data[j * STRIDE + 2])
	return {"pos": a.lerp(b, k), "heading": lerp_angle(data[i * STRIDE + 3], data[j * STRIDE + 3], k)}


static func path_for(run_key: String, car_id: String) -> String:
	var prefix := "ghost_headless_" if DisplayServer.get_name() == "headless" else "ghost_"
	return "user://%s%s_%s.dat" % [prefix, run_key.validate_filename().replace(" ", "_").replace("|", "_"), car_id]


func save(run_key: String, car_id: String) -> bool:
	var f := FileAccess.open(path_for(run_key, car_id), FileAccess.WRITE)
	if f == null:
		return false
	f.store_32(1)                 # format version
	f.store_32(data.size())
	f.store_buffer(data.to_byte_array())
	return true


static func load_run(run_key: String, car_id: String) -> GhostRun:
	var p := path_for(run_key, car_id)
	if not FileAccess.file_exists(p):
		return null
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_32() != 1:
		return null
	var n := f.get_32()
	if n <= 0 or n % STRIDE != 0 or n > MAX_SAMPLES * STRIDE:
		return null
	var bytes := f.get_buffer(n * 4)
	if bytes.size() != n * 4:
		return null
	var g := GhostRun.new()
	g.data = bytes.to_float32_array()
	return g


static func wipe(run_key: String, car_id: String) -> void:
	var p := path_for(run_key, car_id)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Removes the saved ghost of every course, direction and car (player action "clear records").
## Returns how many files were removed.
static func wipe_all() -> int:
	var n := 0
	for def: Dictionary in TrackCatalog.every():
		for rev: bool in [false, true]:
			for car: Dictionary in CarCatalog.all():
				var key := TrackCatalog.run_key(def, rev)
				if FileAccess.file_exists(path_for(key, car["id"])):
					wipe(key, car["id"])
					n += 1
	return n
