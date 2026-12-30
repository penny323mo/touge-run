extends SceneTree
const SITES := [[-27.54,-306.85,.01,0],[-24.92,-306.91,-.024,0],[-22.41,-306.93,.025,1],[-19.88,-306.91,0.,1],[-35.48,-306.92,-1.158,2],[-14.84,-307.03,.012,3],[-7.27,-307.13,-.036,0],[-2.11,-307.06,.023,3],[-47.88,-307.08,.008,3],[27.28,-279.84,0.,3],[49.14,-279.77,0.,3]]
var fleet: ArrayMesh
var bad := 0
func _initialize() -> void:

	var impl: Script=load("res://tools/guia/forecourt_vehicles.gd")
	if not impl or not impl.can_instantiate():
		quit(2)
		return
	var vehicles=impl.new(self)
	var all:=SurfaceTool.new()
	all.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mins := INF
	var longest := 0.
	var lowest := 100.
	var contacts := 0
	var arches := 0
	var blocked := 0
	var side_clearance := INF
	var road_clearance := INF
	for i in SITES.size():
		var t: int=SITES[i][3]
		var ref: Array=SITES[i]
		var p:=Vector2(ref[0],ref[1])
		var d:=Vector2.UP.rotated(ref[2])
		if i>8:
			d=Vector2(82.85,-276.28).direction_to(Vector2(19.25,-277.47))
		var h := 3.838583+.052 if i<9 else 2.78+.051
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		vehicles.parked(st,p,d,h,t)
		vehicles.parked(all,p,d,h,t)
		st.index()
		var m := st.commit()
		var dims: Vector4=impl.MODELS[t]
		var o := Vector3(p.x,h,p.y)
		var z := Vector3(d.x,0.,d.y)
		var x := Vector3.UP.cross(z)
		var values:=m.surface_get_arrays(0)
		var vertices: PackedVector3Array=values[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array=values[Mesh.ARRAY_INDEX]
		var normals: PackedVector3Array=values[Mesh.ARRAY_NORMAL]
		var tyres := {}
		for v in vertices:
			var q := v-o
			var u := x.dot(q)
			var a := z.dot(q)
			if absf(u)>dims.y+.00008 or absf(a)>dims.x+.00008 or q.y<-.00008 or not v.is_finite():
				print("outside ",i," ",q)
				bad+=1
			if absf(q.y)<.00008 and absf(u)>dims.y-.25 and absf(absf(a)-dims.w)<.00008:
				tyres[Vector2(signf(u),signf(a))]=true
			if i<9:
				side_clearance=minf(side_clearance,v.z-(-311.405+1.60))
				road_clearance=minf(road_clearance,-303.2-v.z)
		contacts+=tyres.size()
		for k in range(0,ix.size(),3):
			var a:=vertices[ix[k]];var b:=vertices[ix[k+1]];var c:=vertices[ix[k+2]]
			var cross:=(c-a).cross(b-a)
			var area:=cross.length()*.5
			mins=minf(mins,area)
			if area<.0000001 or not normals[ix[k]].is_normalized() or cross.dot(normals[ix[k]])<=0.:
				print("bad face ",i," ",a," ",b," ",c," ,",normals[ix[k]])
				bad+=1
		var tri:=m.generate_triangle_mesh()
		for xside: float in [-1.,1.]:
			for axis: float in [-1.,1.]:
				for k in range(-65,66,5):
					var angle:=deg_to_rad(k)
					var at := o+Vector3.UP*(dims.z+cos(angle)*(dims.z+.02))+z*(axis*dims.w+sin(angle)*(dims.z+.02))
					var hit:=tri.intersect_segment(at+x*xside*(dims.y+.1),at+x*xside*(dims.y-.14))
					arches+=1
					if not hit.is_empty():
						blocked+=1
	print("road edge gap ",road_clearance," m, lane gap ",side_clearance," m. wheel contacts ",contacts,"/44. arch hits ",blocked," of ",arches,". min triangle area ",mins)
	all.index()
	fleet=all.commit()
	var test:=fleet.generate_triangle_mesh()
	var lanes:=0
	var violations:=0
	for z: float in [-311.405,-317.88]:
		for y: float in [4.26,5.44,6.07,7.38]:
			for line in range(-8,9):
				var a:=Vector3(10.1,y,z+line*.20)
				var b:=Vector3(-54.6,y,a.z)
				lanes+=1
				if not test.intersect_segment(a,b).is_empty():violations+=1
	print("surfaces ",fleet.get_surface_count(),", faces ",fleet.surface_get_array_index_len(0)/3,", vertices ",fleet.surface_get_array_len(0),", lane hits ",violations," of ",lanes,", malformed ",bad)
	quit(0 if not (violations or bad or blocked or contacts!=44 or side_clearance<0 or road_clearance<0) else 1)
