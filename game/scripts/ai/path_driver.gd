class_name PathDriver
extends RefCounted
## Minimal pure-pursuit driver producing VehicleInputFrame from a TrackPath.
## Used by the end-to-end track test now; seed of the P1 AI opponent later.

var path: TrackPath
var lat_accel_budget: float = 7.5   ## m/s² used to choose corner speed
var tight_bend_extra_grip: float = 0.0   ## extra lateral acceleration available when sliding in tight bends
var brake_decel: float = 6.5        ## m/s² assumed when planning braking
var max_speed: float = 43.0
var index: int = 0
var lane: float = 0.0               ## m right of the centreline the driver aims at (versus mode: passing room)


func _init(p: TrackPath) -> void:
	path = p


## "Beginner" input: throttle pinned, never brakes, steers hard at the road ahead (full stick in
## corners). Used to prove the handling is forgiving: this must get round every track.
func drive_flat_out(car: ArcadeCar) -> VehicleInputFrame:
	index = path.nearest_index(car.global_position, index)
	var look := index + int((8.0 + car.state.speed() * 0.5) / TrackPath.DS)
	var to := path.positions[mini(look, path.count() - 1)] - car.global_position
	var ang := atan2(to.dot(car.global_transform.basis.x), to.dot(-car.global_transform.basis.z))
	var f := VehicleInputFrame.new()
	f.steer = clampf(ang * 3.5, -1.0, 1.0)
	f.throttle = 1.0
	return f


func drive(car: ArcadeCar) -> VehicleInputFrame:
	index = path.nearest_index(car.global_position, index)
	var v := car.state.speed()
	var look := index + int((6.0 + v * 0.45) / TrackPath.DS)
	look = mini(look, path.count() - 1)
	var target := path.positions[look] + path.right(look) * lane
	var to := target - car.global_position
	var fwd := -car.global_transform.basis.z
	var right := car.global_transform.basis.x
	var ang := atan2(to.dot(right), to.dot(fwd))  # + = target to the right
	var f := VehicleInputFrame.new()
	f.steer = clampf(ang * 2.2, -0.55, 0.55)   # stays below the auto-drift threshold: this driver corners on grip
	# Speed plan: tightest allowed speed over the braking horizon.
	var allowed := max_speed
	var horizon := int((v * v / (2.0 * brake_decel) + 25.0) / TrackPath.DS)
	for i in range(index, mini(index + horizon, path.count())):
		var k := absf(path.curvature[i])
		if k > 0.0:
			var dist := (i - index) * TrackPath.DS
			var budget := lat_accel_budget + tight_bend_extra_grip * smoothstep(0.01, 0.02, k)
			var corner_v := sqrt(budget / k)
			allowed = minf(allowed, sqrt(corner_v * corner_v + 2.0 * brake_decel * dist))
	if v < allowed - 1.0:
		f.throttle = 1.0
	elif v > allowed + 1.0:
		f.brake = clampf((v - allowed) / 4.0, 0.2, 1.0)
	else:
		f.throttle = 0.35
	return f


func progress() -> float:
	return path.distance_at(index)
