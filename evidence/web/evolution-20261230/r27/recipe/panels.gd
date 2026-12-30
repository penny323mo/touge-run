extends SceneTree
## Track the existing landmark by name, not by item order.
func _initialize() -> void:
	var lib:=load("res://game/assets/models/trk15_landmarks.res") as MeshLibrary
	for id in lib.get_item_list():
		if lib.get_item_name(id)!="president-hotel":
			continue
		var mesh:=lib.get_item_mesh(id)
		var arrays:=mesh.surface_get_arrays(0)
		var vs: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var cs: PackedColorArray=arrays[Mesh.ARRAY_COLOR]
		var groups:={}
		for i in vs.size():
			var v:=vs[i]
			var k:=cs[i].to_html()
			if not groups.has(k):
				groups[k]={"count":0,"bound":AABB(v,Vector3.ZERO),"edges":{}}
			var g: Dictionary=groups[k]
			g.count+=1
			g.bound=g.bound.expand(v)
			if v.y>20.4 or v.x<-474.0 or ns[i].x<.6:
				continue
			g.edges[snappedf(v.y,.001)]=true
		print("PRESIDENT ",id," ",mesh.get_aabb()," ",vs.size()," vertices")
		for key:String in groups:
			var g:Dictionary=groups[key]
			var ys:Array=g.edges.keys()
			ys.sort()
			print(key," ",g.count," ",g.bound," ",ys.slice(0,4)," heights ",ys.size())
		quit()
		return
	quit(1)
