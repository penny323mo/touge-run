extends SceneTree

func _initialize() -> void:
	probe.call_deferred()

func probe() -> void:
	var suite := preload("res://tests/unit/test_garage_rigs.gd").new()
	var car := suite._car("gt")
	car.state.v_fwd = 23.
	var body: Node3D = car.visual_root.get_node("Body")
	var parts := body.find_children("*","MeshInstance3D",true,false)
	for travel: float in [1.0,.8,.75,.7,.65,.6]:
		car.set("_body_travel", travel)
		var lows := {}
		for turn: float in [-1.25,1.25]:
			car.state.yaw_rate=turn
			for brake: float in [0.,1.]:
				car.input_frame.brake=brake
				car.input_frame.throttle=1.-brake
				car._update_visuals(2.)
				for part: MeshInstance3D in parts:
					if part.mesh==null or not part.visible or part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
						continue
					var exact := suite._lowest(car.visual_root,part)*1000.
					lows[part.name] = minf(exact,lows.get(part.name,INF))
		print("TRAVEL ",travel," ",lows)
	car.free()
	quit()
