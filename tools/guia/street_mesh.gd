extends RefCounted
## Offline street elevations in the same metre grid as web/guia.json.
## The district batch supplies a fixed sun, local glass and lit rooms.
const LIMESTONE := Color("decdb4", .794)
const FACING := Color("b7b0a6", .795)
const METAL := Color("79858a")
const DARK := Color("242a31")
const BRONZE := Color("a17a44")
const GOLD := Color("e6b347")
const WARM := Color("ffcd77", .82)
const LIGHT := Color("fff2c7", .818)
const DOWNLIGHT := Color("ffe2ad", .818)
const BLUE := Color("97f6ff", .819)
const ROOM := Color("213d50")
const GLASS := Color("1b3445", .95)
const LOBBY := Color("16282d", .928)
var writer
var st: SurfaceTool


func _init(baker) -> void:
	writer = baker


func _xyz(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x,y,p.y)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color) -> void:
	st.set_color(paint)
	st.set_normal((d-a).cross(b-a).normalized())
	st.set_uv(Vector2.ZERO)
	for p: Vector3 in [a,b,c,a,c,d]:
		st.add_vertex(p)


# A closed soffit, top and flanks along a graded span. Shared cross
# sections at each joint avoid daylight between sloping deck segments.
func _beam(a: Vector2, b: Vector2, ya: float, yb: float, width: float, height: float, paint: Color, fixture := false) -> void:
	var u := a.direction_to(b)
	var n := Vector2(-u.y,u.x) * width * .5
	var p := _xyz(a+n,ya)
	var q := _xyz(b+n,yb)
	var r := _xyz(b-n,yb)
	var s := _xyz(a-n,ya)
	var h := Vector3.UP*height
	# Mark only the underside of actual fixtures for the offline light
	# transport. Letters, lit windows and lit trim have no downward beam.
	var lower := paint.darkened(.23)
	if fixture:
		lower.a = .552 if paint == DOWNLIGHT else .572
	_quad(p,q,r,s,lower)
	_quad(s+h,r+h,q+h,p+h,paint)
	_quad(p+h,q+h,q,p,paint)
	_quad(r+h,s+h,s,r,paint)
	_quad(s+h,p+h,p,s,paint)
	_quad(q+h,r+h,r,q,paint)


# Only dedicated luminaires feed the light bake. Signs, indicator
# boxes and fountain trim may share LIGHT without lighting the floor.
func _lamp(a: Vector2, b: Vector2, ya: float, yb: float, width: float, height: float, paint := LIGHT) -> void:
	_beam(a,b,ya,yb,width,height,paint,true)


func _ceiling_panel(c: Vector2,w: float,d: float,lo: float,hi: float) -> void:
	_lamp(c-Vector2(w*.5,0),c+Vector2(w*.5,0),lo,lo,d,hi-lo)


func _rib(a: Vector2,b: Vector2,lo: float,hi: float,depth: float,paint: Color) -> void:
	var u := a.direction_to(b)
	writer._rib(st,a,b,Vector2(u.y,-u.x),lo,hi,depth,paint)


func _box(c: Vector2,w: float,d: float,lo: float,hi: float,paint: Color) -> void:
	_beam(c-Vector2(w*.5,0),c+Vector2(w*.5,0),lo,lo,d,hi-lo,paint)


func _balcony(a: Vector2,b: Vector2,lo: float,hi: float,bays: int,floors: int,paint: Color) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	writer._rooms(st,a+n*.02,b+n*.02,lo,hi,bays,floors,ROOM)
	for floor_id in floors:
		var y := lerpf(lo,hi,floor_id/float(floors))
		_rib(a,b,y,y+.49,.22,paint)
		_rib(a,b,y+.49,y+.63,.31,METAL)
	for i in bays:
		var p := a.lerp(b,float(i)/bays)
		_rib(p,p+u*.21,lo,hi,.35,paint)


# Bake the front and exposed outline of each glyph. Do not extrude
# internal triangle edges. The requested width and height are ink bounds.
func _raised_letters(c: Vector2,n: Vector2,y: float,w: float,h: float,depth: float,text: String,paint: Color,weight := 600,edge := Color("cca16c",.652)) -> void:
	var temp := SurfaceTool.new()
	temp.begin(Mesh.PRIMITIVE_TRIANGLES)
	writer._letter(temp,Vector2.ZERO,Vector2.DOWN,0.,0.,text,paint,1.,1.,weight)
	var source: PackedVector3Array = temp.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	if source.is_empty():
		writer.failed=true
		return
	var bounds := AABB(source[0],Vector3.ZERO)
	for p in source:
		bounds=bounds.expand(p)
	if bounds.size.x<.001 or bounds.size.y<.001:
		writer.failed=true
		return
	var face := _xyz(n,0.)
	var right := Vector3.UP.cross(face)
	var origin := _xyz(c,y)
	var outline := {}
	var vertices := PackedVector3Array()
	for p in source:
		var x := (p.x-bounds.get_center().x)*w/bounds.size.x
		var v := (p.y-bounds.get_center().y)*h/bounds.size.y
		vertices.append(origin+right*x+Vector3.UP*v)
	st.set_uv(Vector2.ZERO)
	st.set_normal(face)
	st.set_color(paint)
	for i in range(0,vertices.size(),3):
		var a := vertices[i]
		var b := vertices[i+1]
		var d := vertices[i+2]
		var norm := (d-a).cross(b-a)
		if norm.length_squared()<=1.e-16:
			continue
		for j in 3:
			var p := vertices[i+j]
			var q := vertices[i+(j+1)%3]
			st.add_vertex(p)
			if p==q:
				continue
			var key := [p,q] if p<q else [q,p]
			if outline.has(key):
				outline.erase(key)
			else:
				outline[key]=[p,q] if norm.dot(face)>0. else [q,p]
	for pair: Array in outline.values():
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		_quad(b,a,a-face*depth,b-face*depth,edge)
