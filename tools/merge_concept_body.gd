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
	print("merged %d parts into %d surfaces, %d triangles -> %s (%s)" % [parts, order.size(), tris, OUT, error_string(err)])
	model.free()
	quit(0 if err == OK else 1)


func _relative(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
