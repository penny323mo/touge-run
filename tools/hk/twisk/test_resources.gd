extends SceneTree
## Match the meshes against verify.py's wind and height envelopes.
## Ground clearance is valid only when BOTH checks succeed.
const PREFIX := "res://game/assets/models/trk17_"
const WIND := .01383 # length(vec2(1.47 * .009, .004)), rounded up
var errors := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		errors += 1


func _initialize() -> void:
	var cover := load(PREFIX+"cover.res") as Image
	check(cover!=null and cover.get_format()==Image.FORMAT_R8 and cover.has_meta("projection"),"Missing sky coverage")
	for table: String in ["granite","canopy"]:
		var relief := load(PREFIX+table+".res") as Image
		var side := 640 if table=="granite" else 512
		check(relief!=null and relief.get_size()==Vector2i(side,side) and relief.get_format()==Image.FORMAT_RGB8,"Bad packed relief")
	var glass := load(PREFIX+"frontage.res") as Image
	check(glass!=null and glass.get_size()==Vector2i(512,256) and glass.get_format()==Image.FORMAT_RGBA8 and glass.get_mipmap_count()>=7,"Bad facade coefficients")
	var skyline := load(PREFIX+"skyline.res") as Image
	check(skyline!=null and skyline.get_size()==Vector2i(768,288) and skyline.get_format()==Image.FORMAT_RGBA8,"Bad skyline layers")
	for name: String in ["woods","understory"]:
		var field := load(PREFIX+name+".res") as TreeField
		check(field!=null and field.mesh!=null,"Missing "+name+" mesh")
		if field!=null and field.mesh!=null and cover!=null and cover.has_meta("projection"):
			inspect(field,name=="understory",cover)
	print("TWISK RESOURCES errors ",errors)
	quit(1 if errors else 0)


func inspect(field: TreeField, shrub: bool, cover: Image) -> void:
	var mesh := field.mesh
	var b := mesh.get_aabb()
	var width := maxf(b.size.x,b.size.z)
	var a := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var parts: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var tex: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var radius := 0.
	var low := INF
	for i in vertices.size():
		var p := vertices[i]
		radius = maxf(radius,(Vector2(p.x,p.z).length()+WIND)/width)
		if parts[i].x>.5:
			check(tex[i].x>.375 and tex[i].x<.75,"Spray outside broadleaf atlas")
		else:
			check(tex[i].x>.75 and tex[i].x<1.,"Stem outside bark atlas")
		check(tex[i].y>=0. and tex[i].y<=1.,"Bad UV height")
	# Test the lowest corner of any face that can leave the basal cylinder.
	# This also covers the partway crossing of a slanted branch.
	for j in range(0,indices.size(),3):
		var edge := 0.
		var bottom := INF
		for k in 3:
			var p := vertices[indices[j+k]]
			bottom = minf(p.y,bottom)
			edge = maxf(edge,(Vector2(p.x,p.z).length()+WIND)/width)
		if edge>.135:
			low = minf(low,bottom)
	check(radius <= (.61 if shrub else .615), "Crown exceeds wind envelope")
	check(indices.size()/3 <= (64 if shrub else 420), "Over triangle budget")
	var projection: Vector3 = cover.get_meta("projection")
	var min_height := INF
	var missed := 0
	for i in field.instance_count():
		var pose := field.transform_at(i)
		var size := pose.basis.y.length()*b.size.y
		check(is_equal_approx(pose.basis.x.length(),pose.basis.z.length()) and pose.basis.y.normalized().is_equal_approx(Vector3.UP),"Skewed stand")
		if shrub:
			continue
		var sink := clampf(pose.basis.x.length()*.034,.16,.32)
		min_height = minf(min_height,(low-b.position.y)/b.size.y - sink/size)
		var uv := (Vector2(pose.origin.x,pose.origin.z)-Vector2(projection.x,projection.y))*projection.z
		var pixel := Vector2i((uv*Vector2(cover.get_size())).floor())
		if not Rect2i(Vector2i.ZERO,cover.get_size()).has_point(pixel) or cover.get_pixelv(pixel).r<=0.:
			missed += 1
	check(shrub or min_height>=.15,"Branch below verified clearance")
	check(missed==0,"Crown omitted from sky mask")
	print(mesh.resource_name," instances ",field.instance_count()," triangles ",indices.size()/3,
			" wind radius/width ",radius," branch floor ",min_height if not shrub else 0.," missing ",missed)
