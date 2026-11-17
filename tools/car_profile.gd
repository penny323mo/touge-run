extends SceneTree
## Prints each car's body top height (m above the car origin's ground) along its length, from the nose back.
## Used to place the bonnet camera. godot --headless --path . --script tools/car_profile.gd
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	for def: Dictionary in CarCatalog.all():
		var spec := CarCatalog.make_spec(def)
		var holder := Node3D.new()
		root.add_child(holder)
		CarVisualBuilder.build_visual(holder, spec, CarCatalog.look(def))
		var tops: Array[float] = []
		var n := 12
		for i in n:
			tops.append(-INF)
		var ground := INF
		for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			var xf := Transform3D.IDENTITY
			var nd: Node = mi
			while nd != holder:
				xf = (nd as Node3D).transform * xf
				nd = nd.get_parent()
			for s in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s)
				for v: Vector3 in arr[Mesh.ARRAY_VERTEX]:
					var p := xf * v
					ground = minf(ground, p.y)
					if absf(p.x) > 0.35:   # centre strip only (bonnet ridge, not mirrors)
						continue
					var from_nose := p.z + spec.length * 0.5   # front is -Z
					var k := int(from_nose / 0.25)
					if k >= 0 and k < n:
						tops[k] = maxf(tops[k], p.y)
		var line := "%-6s len %.2f ground %.2f |" % [def["id"], spec.length, ground]
		for k in n:
			line += " %.2f" % (tops[k] - ground)
		print(line)
		holder.queue_free()
	quit()
