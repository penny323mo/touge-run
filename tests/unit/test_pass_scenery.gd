extends TestCase
## Both directions must place the concrete and the wires on the same side of
## the road. Include other bends when measuring clearance at switchbacks.


func test_all_routes_leave_room_for_the_car_and_tunnel_portals() -> void:
	var posts := 0
	var banks := 0
	var nearest := INF
	for course: Dictionary in TrackCatalog.every():
		var path := TrackCatalog.build_path(course)
		var sites := PassScenery.posts(course, path)
		var key := TrackCatalog.file_key(course)
		if not PassScenery.rural(course):
			check(sites.is_empty(), key + " no rural scenery in town or on a circuit")
			continue
		check(not sites.is_empty(), key + " has roadside posts")
		for i: int in sites:
			var p := PassScenery.anchor(path, i).origin
			var near_i := path.nearest_index(p)
			var clearance := p.distance_to(path.positions[near_i])
			nearest = minf(nearest, clearance)
			check(clearance > 4.55 and not TrackCatalog.in_tunnel(course, path.distance_at(i), 14.0), "%s post %d clear (%.2f m)" % [key, i, clearance])
			posts += 1
		var direct := Node3D.new()
		var opposite := Node3D.new()
		var theme := TrackTheme.get_theme(course.theme)
		PassScenery.install(direct, path, course, theme)
		PassScenery.install(opposite, path.reversed(), TrackCatalog.reversed_def(course, path.length), theme)
		var bank := (direct.get_node("CutSlope") as MeshInstance3D).mesh
		var other := (opposite.get_node("CutSlope") as MeshInstance3D).mesh
		var points: PackedVector3Array = bank.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var match_points: PackedVector3Array = other.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var same := points.size() == match_points.size()
		var minimum := INF
		var portals := 0
		for i in path.count():
			var point := points[i * 4 + 1]
			same = same and point.distance_to(match_points[i * 4 + 1]) < 0.002
			if point.y < path.positions[i].y:
				continue
			if TrackCatalog.in_tunnel(course, path.distance_at(i), 18.0):
				portals += 1
			minimum = minf(minimum, point.distance_to(path.positions[path.nearest_index(point)]))
			banks += 1
		check(same and minimum > 4.55 and portals == 0, "%s bank near either lane %.2f m, portals %d, reverse %s" % [key, minimum, portals, same])
		_check_tree_clearance(key, path, points)
		var back_sites := PassScenery.posts(course, path.reversed().reversed())
		check(sites == back_sites and direct.get_child_count() == opposite.get_child_count(), key + " both directions have the same posts")
		check(direct.find_children("*", "CollisionObject3D", true, false).is_empty(), key + " no new collision")
		direct.free()
		opposite.free()
	check(posts > 0 and banks > 0, "tested visible road furniture")
	note("%d poles (closest %.2f m), %d exposed bank sections" % [posts, nearest, banks])


func _check_tree_clearance(key: String, path: TrackPath, points: PackedVector3Array) -> void:
	var nearest := INF
	var s := 0.0
	for field_name: String in ["trees", "trees_b"]:
		var file := "res://game/assets/models/%s_%s.res" % [key, field_name]
		if not ResourceLoader.exists(file):
			continue
		var field := load(file) as TreeField
		for j in field.instance_count():
			var pos := field.transform_at(j).origin
			var i := path.nearest_index(pos)
			var offset := pos - path.positions[i]
			# Trees beyond the start/finish also project to the endpoint.
			if absf(offset.dot(path.forward(i))) > TrackPath.DS:
				continue
			var lateral := -offset.dot(path.right(i))
			var top := points[i * 4 + 2] - path.positions[i]
			if lateral <= 0.0 or top.y <= 0.0 or offset.y > top.y:
				continue
			var margin := lateral + top.dot(path.right(i))
			if margin < nearest:
				nearest = margin
				s = path.distance_at(i)
	check(nearest >= 0.20, "%s tree at %.1f m has %.2f m behind the wall cap" % [key, s, nearest])
