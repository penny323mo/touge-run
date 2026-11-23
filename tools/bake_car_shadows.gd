extends SceneTree
## Shadow casters for the prepared car bodies (2026-11-24): each body (90-110k triangles) was drawn a
## second time as its shadow proxy, into both shadow splits; a car was most of a frame's triangles.
## Each body's surfaces at their coarsest generated LOD, one surface, positions only, saved as
## cars/<body>_shadow.res (split_pck.py puts it in the car's own pack). Bodies under MIN_TRIS keep
## their own mesh. Re-run after tools/prep_cars.gd / build_concept_car.gd:
##   godot --headless --path . --script tools/bake_car_shadows.gd
const MIN_TRIS := 20000
const TARGET := 0.08            ## share of the body's triangles the shadow caster keeps


func _initialize() -> void:
	var ok := true
	for f: String in DirAccess.get_files_at(CarVisualBuilder.CARS_DIR):
		if not f.ends_with(".scn"):
			continue
		var body_id := f.get_basename()
		var src := (load(CarVisualBuilder.CARS_DIR + f) as PackedScene).instantiate()
		var body := src.get_node_or_null("Body") as MeshInstance3D
		if body == null:
			src.free()
			continue
		var im := ImporterMesh.new()
		var tris := 0
		for si in body.mesh.get_surface_count():
			var arr := body.mesh.surface_get_arrays(si)
			if arr[Mesh.ARRAY_INDEX] == null or (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
				var n := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				var seq := PackedInt32Array()
				seq.resize(n)
				for i in n:
					seq[i] = i
				arr[Mesh.ARRAY_INDEX] = seq
			tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		src.free()
		var out := CarVisualBuilder.CARS_DIR + body_id + "_shadow.res"
		if tris < MIN_TRIS:
			if FileAccess.file_exists(out):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(out))
			continue
		im.generate_lods(25.0, 60.0, [])
		var verts := PackedVector3Array()
		var idx := PackedInt32Array()
		for si in im.get_surface_count():
			var arr := im.get_surface_arrays(si)
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			# the first LOD at or under TARGET of the surface's triangles (the coarsest one, ~0.5%, lost the
			# body's outline)
			for l in im.get_surface_lod_count(si):
				var li := im.get_surface_lod_indices(si, l)
				if li.size() <= ix.size() * TARGET:
					ix = li
					break
			var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var remap := {}                          # only the vertices the coarse triangles use
			for i in ix:
				if not remap.has(i):
					remap[i] = verts.size()
					verts.append(sv[i])
				idx.append(int(remap[i]))
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = verts
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var e := ResourceSaver.save(m, out, ResourceSaver.FLAG_COMPRESS)
		print("shadow %s: %d -> %d triangles (%s)" % [body_id, tris, idx.size() / 3, error_string(e)])
		ok = ok and e == OK
	quit(0 if ok else 1)
