extends SceneTree
## The headless renderer does not retain MultiMesh transforms. Inspect the
## actual oriented panels submitted to the sign reservation map instead.
func _initialize() -> void:
	var errors := 0
	for rev in [false,true]:
		var path := TrackCatalog.build_path(TrackCatalog.MACAU,rev)
		var def := TrackCatalog.reversed_def(TrackCatalog.MACAU,path.length) if rev else TrackCatalog.MACAU
		var track := Node3D.new()
		var signs := TrackBuilder.SignVerge.new()
		var panels := {}
		# Use road edges, not nearest centreline. At Melco the opposite arm
		# can be closer in XZ but several metres above the mounting point.
		var mounts := {}
		for i in path.count():
			for side: float in [-1.,1.]:
				var p := path.positions[i] + path.right(i)*(path.rail(i)+.69)*side
				for extra: float in [.0,.57]:
					var at := p + Basis(Vector3.UP,path.headings[i]).x*side*extra
					mounts[Vector2(at.x,at.z)] = path.positions[i].y
		TrackBuilder._def = def
		TrackBuilder._brake_boards(track,path,signs)
		for cell in signs.cells.values():
			for xf: Transform3D in cell:
				panels[xf] = xf.basis.y.length() * .45
		var braking := panels.size()
		for group: Array in TrackBuilder.chevron_places(path,TrackBuilder.chevron_radius(TrackTheme.get_theme("city")),def).values():
			for xf: Transform3D in group:
				panels[xf] = .54
		var low := 0
		var worst := INF
		for xf: Transform3D in panels:
			var origin := xf.origin
			var key := Vector2(origin.x,origin.z)
			if not mounts.has(key):
				errors += 1
				continue
			var above := origin.y - float(mounts[key]) - float(panels[xf]) - 3.33
			worst = minf(worst,above)
			if above < .04:
				low += 1
		print("reverse ",rev," number boards ",braking," arrows ",panels.size()-braking,
			" below clearance ",low," minimum gap ",worst)
		if low>0 or braking<3 or panels.size()<=braking:
			errors += 1
		track.free()
	quit(1 if errors else 0)
