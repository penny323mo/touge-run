extends SceneTree
## Prints stats + ASCII map for every track: godot --headless --path . --script tools/track_stats.gd
func _initialize() -> void:
	for def: Dictionary in TrackCatalog.every():
		var p := TrackCatalog.build_path(def)
		var n := p.count()
		var mn := Vector3(INF, INF, INF)
		var mx := -mn
		for v in p.positions:
			mn = mn.min(v)
			mx = mx.max(v)
		var min_sep := INF
		var at := Vector2i.ZERO
		for i in range(0, n, 2):
			for j in range(i + 40, n, 2):
				var d := Vector2(p.positions[i].x - p.positions[j].x, p.positions[i].z - p.positions[j].z).length()
				if d < min_sep:
					min_sep = d
					at = Vector2i(i, j)
		print("\n== %s %s: length %.0f m, bbox %.0fx%.0f, y[%.1f..%.1f], min sep %.1f m (s=%.0f vs %.0f)" % [def["id"], def["name"], p.length, mx.x - mn.x, mx.z - mn.z, mn.y, mx.y, min_sep, p.distance_at(at.x), p.distance_at(at.y)])
		var W := 78
		var H := 26
		var grid: Array = []
		for r in H:
			grid.append(" ".repeat(W).split(""))
		var span := maxf(mx.x - mn.x, (mx.z - mn.z) * 2.0)
		for i in n:
			var c := int((p.positions[i].x - mn.x) / span * (W - 1))
			var r := int((p.positions[i].z - mn.z) * 2.0 / span * (W - 1) / 2.0 * (float(H) / (W / 2.0)))
			r = clampi(int((p.positions[i].z - mn.z) / maxf(mx.z - mn.z, 1.0) * (H - 1)), 0, H - 1)
			grid[r][clampi(c, 0, W - 1)] = "S" if i < 4 else ("F" if i > n - 4 else str(int(p.distance_at(i) / p.length * 9.99)))
		for r in H:
			var line := "".join(grid[r])
			if line.strip_edges() != "":
				print(line)
	quit()
