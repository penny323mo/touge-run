extends SceneTree
## The CONCEPT GT body as ONE mesh (2026-11-23: the model's ~45 body parts were one draw call each,
## twice with shadows; on a phone the two cars of a race cost more draw calls than the course).
## Everything under the shipped model except the four wheels and the parts CarVisualBuilder hides is
## merged per material, in the model's own space, and given LODs (the parts had them: merging at run
## time lost them and drew 270k more triangles). CarVisualBuilder._build_model puts it in place of the
## parts when the file exists. Re-run after tools/strip_car.gd:
##   godot --headless --path . --script tools/merge_concept_body.gd
const SRC := "res://game/assets/models/car_concept.glb"
const OUT := "res://game/assets/models/car_concept_body.res"
const WHEELS: Array[String] = ["WheelFrontL", "WheelFrontR", "WheelRearL", "WheelRearR"]
const LEAN := "res://game/assets/models/car_concept_lean.scn"
const SHADOW := "res://game/assets/models/car_concept_shadow.res"


func _initialize() -> void:
	var model := (load(SRC) as PackedScene).instantiate() as Node3D
	var groups: Dictionary = {}
	var order: Array[Material] = []
	var parts := 0
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not CarVisualBuilder.concept_body_part(mi, model):
			continue
		parts += 1
		var xf := _relative(mi, model)
		for si in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(si)
			if not groups.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[mat] = st
				order.append(mat)
			(groups[mat] as SurfaceTool).append_from(mi.mesh, si, xf)
	var im := ImporterMesh.new()
	var tris := 0
	for mat: Material in order:
		var st := groups[mat] as SurfaceTool
		st.index()
		var arrays := st.commit_to_arrays()
		tris += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat, String(mat.resource_name) if mat else "")
	im.generate_lods(25.0, 60.0, [])
	var mesh := im.get_mesh()
	var err := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS)
	if err == OK:
		err = _shadow_mesh(im)
	print("merged %d parts into %d surfaces, %d triangles -> %s (%s)" % [parts, order.size(), tris, OUT, error_string(err)])
	model.free()
	var lean_err := _lean()
	quit(0 if err == OK and lean_err == OK else 1)


## The model the game ships (2026-11-24): the wheels only. The body parts (now in OUT), the hidden
## cabin, engine and wipers were still uploaded to the GPU and held in memory on every phone; the
## source .glb is left out of the export. A part that carries a wheel below it keeps its node with no
## mesh. Meshes are copied so the scene holds them itself (no reference into the .glb).
func _lean() -> Error:
	var model := (load(SRC) as PackedScene).instantiate() as Node3D
	var dropped := 0
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		if not is_instance_valid(n):
			continue
		var mi := n as MeshInstance3D
		var wheel_inside := false
		for w: String in WHEELS:
			var wn := model.find_child(w, true, false)
			wheel_inside = wheel_inside or (wn != null and mi.is_ancestor_of(wn))
		if CarVisualBuilder.concept_body_part(mi, model) or (CarVisualBuilder._concept_hidden(String(mi.name)) and _outside_wheels(mi, model)):
			dropped += 1
			if wheel_inside:
				mi.mesh = null
			else:
				mi.get_parent().remove_child(mi)
				mi.free()
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			mi.mesh = mi.mesh.duplicate(true)
		for c: Node in [mi]:
			c.owner = model
	for n: Node in model.find_children("*", "", true, false):
		n.owner = model
	var ps := PackedScene.new()
	var e := ps.pack(model)
	if e == OK:
		e = ResourceSaver.save(ps, LEAN, ResourceSaver.FLAG_COMPRESS)
	print("lean model: %d parts dropped -> %s (%s)" % [dropped, LEAN, error_string(e)])
	model.free()
	return e


func _outside_wheels(mi: Node, model: Node) -> bool:
	var cur: Node = mi
	while cur != null and cur != model:
		if String(cur.name) in WHEELS:
			return false
		cur = cur.get_parent()
	return true


## The body's shadow caster (2026-11-24: the full 79k-triangle body drawn into both shadow splits was
## most of a frame's triangles): every surface at its coarsest generated LOD, one surface, positions only.
func _shadow_mesh(im: ImporterMesh) -> Error:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var full := 0
	for si in im.get_surface_count():
		var arr := im.get_surface_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		full += ix.size() / 3
		for l in im.get_surface_lod_count(si):        # first LOD at or under 8% (as tools/bake_car_shadows.gd)
			var li := im.get_surface_lod_indices(si, l)
			if li.size() <= ix.size() * 0.08:
				ix = li
				break
		var sv: PackedVector3Array = v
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
	var e := ResourceSaver.save(m, SHADOW, ResourceSaver.FLAG_COMPRESS)
	print("shadow caster: %d -> %d triangles -> %s (%s)" % [full, idx.size() / 3, SHADOW, error_string(e)])
	return e


func _relative(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
