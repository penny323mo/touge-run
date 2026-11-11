extends SceneTree
## Prints TRK-01 stats + ASCII map: godot --headless --path . --script tools/track_stats.gd
func _initialize() -> void:
	var p := Trk01.build()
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
	print("length %.0f m, samples %d, bbox x[%.0f..%.0f] z[%.0f..%.0f] y[%.1f..%.1f], drop %.1f m" % [p.length, n, mn.x, mx.x, mn.z, mx.z, mn.y, mx.y, p.positions[0].y - p.positions[n - 1].y])
	print("min separation between non-adjacent centreline points: %.1f m (s=%.0f vs s=%.0f, dy=%.1f)" % [min_sep, p.distance_at(at.x), p.distance_at(at.y), absf(p.positions[at.x].y - p.positions[at.y].y)])
	var W := 100
	var H := 46
	var grid: Array = []
	for r in H:
		grid.append(" ".repeat(W).split(""))
	for i in n:
		var c := int((p.positions[i].x - mn.x) / maxf(mx.x - mn.x, 1.0) * (W - 1))
		var r := int((p.positions[i].z - mn.z) / maxf(mx.z - mn.z, 1.0) * (H - 1))
		grid[r][c] = "S" if i < 5 else ("F" if i > n - 5 else str(int(p.distance_at(i) / p.length * 9.99)))
	for r in H:
		print("".join(grid[r]))
	quit()
