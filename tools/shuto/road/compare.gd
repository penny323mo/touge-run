extends SceneTree
## Offline comparison after a fresh bake. Resource IDs can differ on a new
## machine. Compare what Godot actually exposes to the running game.

func _initialize() -> void:
	var expected := "res://reference/trk18_"
	var produced := "res://game/assets/models/trk18_"
	var keys := OS.get_cmdline_user_args()
	if keys.size()!=10:
		quit(2)
		return
	for key in keys:
		var file := key+".res"
		var old := load(expected+file)
		var new := load(produced+file)
		if not _same(old,new):
			push_error("Rebuild mismatch in "+key)
			quit(1)
			return
		print("C1 MATCH ",key)
	quit()


func _same(a: Resource, b: Resource) -> bool:
	if not a or not b or a.get_class()!=b.get_class():
		return false
	if a is TreeField and b is TreeField:
		return a.instance_count()>0 and a.transforms==b.transforms and a.colors==b.colors
	if a is Image and b is Image:
		return a.get_size()==b.get_size() and a.get_format()==b.get_format() and a.get_data()==b.get_data()
	if a is MeshLibrary and b is MeshLibrary:
		var ids: PackedInt32Array = a.get_item_list()
		if ids.is_empty() or ids!=b.get_item_list():
			return false
		for i in ids:
			var old: ArrayMesh = a.get_item_mesh(i)
			var new: ArrayMesh = b.get_item_mesh(i)
			if not old or not new or old.get_surface_count()!=1 or new.get_surface_count()!=1:
				return false
			if old.surface_get_primitive_type(0)!=new.surface_get_primitive_type(0):
				return false
			if old.surface_get_arrays(0)!=new.surface_get_arrays(0):
				print("Different cell ",i)
				return false
		return true
	return false
