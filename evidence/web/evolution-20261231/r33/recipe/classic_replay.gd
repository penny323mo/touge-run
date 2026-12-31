extends SceneTree
## G01. Run on the original checkout first, then on the candidate, with identical Godot 4.7.
## No scene, player save, or preferences are read. Only deterministic SI dynamics.
const FLEET := ["gt","coupe","muscle","sedan","tofu","hyper","pod","liner"]

func _initialize() -> void:
	var out := {}
	for id: String in FLEET:
		var def := CarCatalog.get_def(id)
		var row := {}
		for grip in [1., .86, .72]:
			var spec := CarCatalog.make_spec(def,grip)
			var s := CarState.new()
			var v := Vector2.ZERO
			var feed := PackedFloat64Array()
			for tick in range(0,60*72):
				var t := tick/60.
				var enabled := t>=8. and t<46.
				var steer := .8*sin(t*1.32)+.19*cos(t*.28) if enabled else 0.
				var drive := 1. if (t<51. or t>65.) else 0.
				var brake := 1. if t>=53. and t<64. else (.55 if enabled and tick%273<15 else 0.)
				var input := VehicleInputFrame.make(steer,drive,brake,enabled and tick%351<16)
				v = CarDynamics.step_world_2d(s,spec,input,1./60.,v)
				feed.append_array(PackedFloat64Array([s.heading,s.v_fwd,s.v_lat,s.steer_angle,s.yaw_rate,
					s.state_time,s.drift_state,s.slip_angle,s.boost_time,s.stopped_time,s.grip_now,v.x,v.y]))
			var hash := HashingContext.new()
			hash.start(HashingContext.HASH_SHA256)
			hash.update(feed.to_byte_array())
			row[str(grip)] = hash.finish().hex_encode()
		var trial := CarTrial.new(def)
		row.trial = [trial.acceleration,trial.sprint,trial.hairpin,trial.exit_kmh,trial.braking,trial.brake_tick]
		row.paint = str(CarCatalog.paints(id))
		out[id] = row
	print(JSON.stringify(out))
	quit()
