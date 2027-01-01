extends SceneTree
## Run with the compatibility renderer. The dummy driver returns identity
## transforms for MultiMesh, which cannot prove a spectator has support.
## Use actual seat tops and live transforms, independent of the bay generator.
const WIDTH := .49
const CELL_SIZE := 3.
const EPS := .025
var bins := {}
var faces := 0
var worst := 0.


func _initialize() -> void:
	if OS.get_environment("GUIA_TEST_PROFILE") != "isolated" or DisplayServer.get_name() == "headless":
		quit(2)
		return
	call_deferred("_exercise")


func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x/CELL_SIZE),floori(point.z/CELL_SIZE))


func _index(node: MeshInstance3D) -> void:
	var mesh := node.mesh
	var points := mesh.get_faces()
	var world := node.global_transform
	for j in range(0,points.size(),3):
		var a := world * points[j]
		var b := world * points[j+1]
		var c := world * points[j+2]
		# Godot uses clockwise front faces. Ignore risers, footboards,
		# roofs, dividers and the underside of each long bench.
		var normal := (c-a).cross(b-a).normalized()
		if normal.y < .985:
			continue
		var short := minf(minf(a.distance_to(b),b.distance_to(c)),c.distance_to(a))
		if absf(short-WIDTH) > .002:
			continue
		var lo := _cell(a.min(b).min(c))
		var hi := _cell(a.max(b).max(c))
		var tri := PackedVector3Array([a,b,c])
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var key := Vector2i(x,z)
				if not bins.has(key):
					bins[key] = []
				bins[key].append(tri)
		faces += 1


func _distance(p: Vector3) -> float:
	var dist := INF
	for tri: PackedVector3Array in bins.get(_cell(p),[]):
		var a := tri[0]
		var ab := Vector2(tri[1].x-a.x,tri[1].z-a.z)
		var ac := Vector2(tri[2].x-a.x,tri[2].z-a.z)
		var ap := Vector2(p.x-a.x,p.z-a.z)
		var det := ab.cross(ac)
		var u := ap.cross(ac)/det
		var v := ab.cross(ap)/det
		if u < -.0001 or v < -.0001 or u+v > 1.0001:
			continue
		var h := a.y + u*(tri[1].y-a.y) + v*(tri[2].y-a.y)
		dist = minf(dist,absf(h-p.y))
	return dist


func _check(scene: Node3D, stands: Dictionary) -> bool:
	var track := scene.get_node("Track")
	var found := {}
	var crowd: Array[MultiMeshInstance3D] = []
	bins.clear()
	faces = 0
	worst = 0.
	for node in track.get_children():
		if node is MeshInstance3D and stands.has(node.mesh):
			found[stands[node.mesh]] = true
			_index(node)
		if node is MultiMeshInstance3D:
			var mat := node.material_override as ShaderMaterial
			if mat == null or mat.shader == null or not mat.shader.resource_path.ends_with("guia_paddock.gdshader"):
				continue
			if mat.get_shader_parameter("crowd") == true and mat.get_shader_parameter("lisboa_tier") != true:
				crowd.append(node)
	var checked := 0
	var gaps := 0
	var edges := 0
	for group in crowd:
		var mm := group.multimesh
		for i in mm.instance_count:
			var frame := group.global_transform * mm.get_instance_transform(i)
			var gap := _distance(frame.origin)
			checked += 1
			if gap > EPS:
				if gaps < 5:
					print("No seat under ",frame.origin," at ",checked," distance ",gap)
				gaps += 1
				continue
			worst = maxf(worst,gap)
			# Test a point inside each hip as well as the seat anchor.
			for side in [-.12,.12]:
				if _distance(frame * Vector3(0.,0.,side)) > EPS:
					if edges < 3:
						print("Hip off bench at ",checked," ",frame.origin)
					edges += 1
	print("Grandstands ",GameConfig.time_of_day," reverse ",GameConfig.reverse," banks ",found.size(),
			" top faces ",faces," groups ",crowd.size()," checked ",checked," gaps ",gaps," hip misses ",edges," max(m) ",worst)
	return found.size() == 6 and faces > 1300 and checked > 4000 and gaps == 0 and edges == 0


func _exercise() -> void:
	GameConfig.track_id = "TRK-15"
	GameConfig.car_id = "gt"
	GameConfig.set_mode_index(0)
	var library := load(GuiaScenery.PREFIX+"district.res") as MeshLibrary
	var stands := {}
	for id in library.get_item_list():
		var name := library.get_item_name(id)
		if name in ["GuiaStand0","GuiaStand1","GuiaStand2","GuiaStand3","GuiaStand4","GuiaStand5"]:
			stands[library.get_item_mesh(id)] = name
	var ok := true
	for reverse in [false,true]:
		GameConfig.time_of_day = "dusk" if reverse else "day"
		GameConfig.reverse = reverse
		var scene: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
		root.add_child(scene)
		# Physics signals still fire while the track is paused for shader
		# warm-up. Night and dusk need extra draws for the two moving lights.
		for j in 180:
			if not paused:
				break
			await process_frame
		if paused:
			push_error("Track remained in lighting warm-up")
			quit(2)
			return
		for j in 8:
			await physics_frame
		if not _check(scene,stands):
			ok = false
		scene.queue_free()
		for j in 8:
			await process_frame
		# The dummy audio mixer runs on real time even with --fixed-fps.
		# Drain the voices and let AudioServer remove retained playbacks.
		if DisplayServer.get_name() != "headless":
			OS.delay_msec(180)
			for j in 6:
				await process_frame
	quit(0 if ok else 1)
