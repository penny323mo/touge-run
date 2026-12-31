extends SceneTree
func _initialize() -> void:
	var course:=TrackCatalog.MACAU
	var lap:=TrackCatalog.build_path(course)
	var points:=[1883.,1885.,1886.,1887.,1888.,1890.,1893.,1952.]
	var all_meshes:=[]
	for layer: String in ["district","landmarks","terrain"]:
		var lib:=load(GuiaScenery.PREFIX+layer+".res") as MeshLibrary
		for id in lib.get_item_list():
			var mesh:=lib.get_item_mesh(id)
			var bounds:=mesh.get_aabb().grow(1.)
			if not bounds.intersects(AABB(Vector3(-920.,-10.,-590.),Vector3(530.,230.,570.))):continue
			all_meshes.append([bounds,layer+"#"+str(id)+"/"+lib.get_item_name(id),mesh])
	var compiled:={}
	var maps:={}
	for hour in ["dawn","dusk","day"]:
		var map:=RoadSun.new()
		map.length=lap.length
		map.image=load(GuiaScenery.PREFIX+"sun_"+hour+".res") as Image
		maps[hour]=map
	var sun:=TrackTheme.sun_direction(TrackTheme.with_conditions(course.theme,"dawn",""))
	print("Direction ",sun)
	for s: float in points:
		var index:=s/lap.length*(lap.count()-1)
		var i:=floori(index)
		var p:=lap.positions[i].lerp(lap.positions[i+1],index-i)+Vector3.UP*.1
		var end:=p+sun*200.
		var dist:=INF
		var name:=""
		var impact:=Vector3.ZERO
		for item in all_meshes:
			if item[0].intersects_segment(p,end)==null: continue
			var id:String=item[1]
			if not compiled.has(id): compiled[id]=item[2].generate_triangle_mesh()
			var mesh:TriangleMesh=compiled[id]
			var hit:=mesh.intersect_segment(p,end)
			if hit.is_empty():continue
			var d:=p.distance_to(hit.position)
			if d<dist:
				dist=d
				name=id
				impact=hit.position
		print("Metres ",s," origin ",p," dawn ",maps.dawn.sample(s,0.)," dusk ",maps.dusk.sample(s,0.)," hit ",name," ",impact," distance ",dist)
	quit()
