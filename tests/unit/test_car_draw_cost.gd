extends TestCase
## Draw cost of the cars (2026-11-23): the CONCEPT GT body is one pre-merged mesh
## (tools/merge_concept_body.gd), its ~36 parts no longer drawn one by one; the wheels still turn on
## their own, and the brake lights still drive the merged body's lamp surface.


func _drawn(n: Node) -> int:
	var c := 0
	for x in n.find_children("*", "GeometryInstance3D", true, false):
		var g := x as GeometryInstance3D
		var shown := true
		var cur: Node = g
		while cur != null and cur != n:
			if cur is Node3D and not (cur as Node3D).visible:
				shown = false
			cur = cur.get_parent()
		if shown:
			c += 1
	return c


func test_concept_body_is_one_mesh() -> void:
	var h := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	var def := CarCatalog.get_def("gt")
	CarVisualBuilder.build_visual(h, CarCatalog.make_spec(def), CarCatalog.look(def, 0))
	var merged := h.find_child("BodyMerged", true, false) as MeshInstance3D
	check(merged != null and merged.mesh.get_surface_count() <= 12, "the body is one mesh with a surface per material")
	var n := _drawn(h)
	check(n <= 32, "the whole car draws %d instances (was 63 before the merge)" % n)
	check(h.find_child("Wheels", true, false).get_child_count() == 4, "four wheels of its own")
	var tail: Variant = h.get_meta("tail_material", null)
	var lit := false
	for s in merged.mesh.get_surface_count():
		lit = lit or merged.mesh.surface_get_material(s) == tail
	check(lit, "the brake lights light the merged body's lamps")
	h.free()
