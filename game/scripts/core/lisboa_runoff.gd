class_name LisboaRunoff
extends RefCounted
## One physical apron in the forward survey, also seen in reverse.
## The timing path never leaves the right turn. The mouth is the exact
## chain of left rail samples [FIRST,LAST], including the intermediate
## vertices. Adjacent surfaces share both height and triangulation.
const FIRST := 918
const LAST := 932
const HOTEL := Vector2(-690.73,-325.21)
const RADII := Vector2(29.44,27.72)
const JOIN_ANGLE := .572892
const SEGMENTS := 14
# The west carriageway (41895726) runs outside the racing line. This
# change in width follows the hotel side only. Interpolate back to the
# ordinary street section before the bridge. Values are metres, not a
# claim about the organiser's exact temporary barrier positions.
const EXTRA := [
	0.,.17,.51,1.05,1.78,2.57,3.45,4.28,5.03,5.73,6.22,6.39,6.24,
	7.07,8.9786,6.7591,5.2684,4.1836,3.3654,2.7517,2.314,2.039,
	1.78,1.48,1.10,.72,.39,.14,0.
]
# Index 932 is the intersection of a normal to the surveyed centre
# line with the outside of the hotel's oval. The next seven widths
# follow that same oval. Sampling the other half by angle avoids the
# singularity where the race normal becomes tangent to the hotel.
const WEST := [
	Vector4(-709.,-284.72,-297.44,3.73),
	Vector4(-728.,-284.26,-297.41,3.67),
	Vector4(-748.,-283.21,-297.34,3.62),
	Vector4(-770.,-282.62,-297.28,3.57)
]
var reverse:=false
var courses: Array[PackedVector3Array] = []
var boundary := PackedVector2Array()
var sides: Array[PackedVector3Array] = []
var left_s: float
var right_s: float
var _sun_patch: Image
var _grid_scale: Vector2
var _grid_offset: Vector2
var _channel: int


static func hotel_verge(i: int) -> float:
	return EXTRA[i-FIRST] if i>=FIRST and i<FIRST+EXTRA.size() else 0.


static func sections() -> Array[Vector4]:
	var rows: Array[Vector4]=[]
	for i in range(1,SEGMENTS+1):
		var t:=float(i)/SEGMENTS
		var place:=HOTEL+Vector2.from_angle(lerpf(JOIN_ANGLE,PI*.5,t))*RADII
		var park:=lerpf(-287.53,-284.98,smoothstep(0.,1.,(-place.x-666.)/20.))
		rows.append(Vector4(place.x,park,place.y,lerpf(3.687204,3.74,t)))
	rows.append_array(WEST)
	return rows


static func portal(path: TrackPath, rev: bool, i: int, side: float) -> bool:
	if side != (1. if rev else -1.): return false
	var n := path.count()-1-i if rev else i
	return n>=FIRST and n<=LAST


static func cut(path: TrackPath, rev: bool, i: int, side: float) -> bool:
	return portal(path,rev,i,side) and portal(path,rev,i+1,side)


func _init(path: TrackPath, rev: bool) -> void:
	reverse=rev
	var entry := PackedVector3Array()
	for i in range(FIRST,LAST+1):
		var j:=path.count()-1-i if rev else i
		var side:=1. if rev else -1.
		entry.append(path.positions[j]+path.right(j)*path.rail(j,side)*side)
	courses.append(entry)
	left_s=path.distance_at(FIRST)
	right_s=path.distance_at(LAST)
	for row: Vector4 in sections():
		var band:=PackedVector3Array()
		for j in entry.size():
			band.append(Vector3(row.x,row.w,lerpf(row.y,row.z,float(j)/(LAST-FIRST))))
		courses.append(band)
	var left:=PackedVector3Array()
	var right:=PackedVector3Array()
	for row in courses:
		left.append(row[0])
		right.append(row[-1])
	sides=[left,right]
	for p in left: boundary.append(Vector2(p.x,p.z))
	for i in range(right.size()-1,-1,-1):
		boundary.append(Vector2(right[i].x,right[i].z))
	for i in range(entry.size()-2,0,-1):
		boundary.append(Vector2(entry[i].x,entry[i].z))


func contains(p: Vector3) -> bool:
	return p.x < -633. and p.z > -312. and p.z < -280. and Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),boundary)


# The per-lap sun strip covers five metres each way. The hotel edge
# and escape go well outside it. Keep only this city block from the
# decoded field that the road material is already uploading.
func set_horizon(image: Image, uv: Vector4, channel: Vector3) -> void:
	if channel==Vector3.ZERO: return
	_channel=1+channel.max_axis_index()
	_grid_scale=Vector2(uv.z,uv.w)*Vector2(image.get_size())
	var origin:=Vector2(uv.x,uv.y)
	var start:=Vector2i(((Vector2(-775.,-345.)-origin)*_grid_scale).floor())
	var end:=Vector2i(((Vector2(-620.,-276.)-origin)*_grid_scale).ceil())
	_sun_patch=image.get_region(Rect2i(start,end-start))
	_grid_offset=origin*_grid_scale+Vector2(start)+Vector2.ONE*.5


func vehicle_cover(p: Vector3, strip: float, path: TrackPath, index: int) -> float:
	if _sun_patch==null or p.x > -623. or p.z < -342. or p.z > -280.: return strip
	var w:=1.
	if not contains(p):
		# Same transition across the shoulder as the asphalt shader.
		var at:=clampi(index,0,path.count()-1)
		var lateral:=(p-path.positions[at]).dot(path.right(at))*(1. if reverse else -1.)
		w=smoothstep(3.5,4.4,lateral)*smoothstep(-341.,-332.,p.z)*smoothstep(623.,633.,-p.x)
		if w<=0.: return strip
	var grid:=Vector2(p.x,p.z)*_grid_scale-_grid_offset
	var i:=Vector2i(grid.floor())
	if i.x<0 or i.y<0 or i.x+1>=_sun_patch.get_width() or i.y+1>=_sun_patch.get_height(): return strip
	var u:=grid-Vector2(i)
	var a:=_sun_patch.get_pixelv(i).lerp(_sun_patch.get_pixel(i.x+1,i.y),u.x)
	var b:=_sun_patch.get_pixel(i.x,i.y+1).lerp(_sun_patch.get_pixel(i.x+1,i.y+1),u.x)
	var altitude: float=a.lerp(b,u.y)[_channel]*255.
	return lerpf(strip,smoothstep(.35,3.2,altitude-p.y),w)


func reset_station(at: float, length: float, rev: bool) -> float:
	var before := length-right_s if rev else left_s
	return floorf(at/length)*length+before-12.


func _floor() -> PackedVector3Array:
	var faces := PackedVector3Array()
	for j in courses.size()-1:
		var near:=courses[j]
		var far:=courses[j+1]
		for i in near.size()-1:
			# Same winding as the timed surface.
			faces.append_array([near[i],far[i],near[i+1],near[i+1],far[i],far[i+1]])
	return faces


func _wall(faces: PackedVector3Array, a: Vector3, b: Vector3) -> void:
	var lo:=Vector3.DOWN*.6
	var hi:=Vector3.UP*2.2
	faces.append_array([a+lo,a+hi,b+lo,b+lo,a+hi,b+hi])


func collision(faces: PackedVector3Array) -> void:
	faces.append_array(_floor())
	for edge in sides:
		for i in edge.size()-1:
			_wall(faces,edge[i],edge[i+1])
	_wall(faces,sides[0][-1],sides[1][-1])


# Share the road pass with the race surface. Alpha 0 denotes the apron,
# with no guide sample. UV2 remains a half-width and not a tunnel.
func _paving() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in courses.size():
		var row := courses[j]
		var half := .5*(row[0].z-row[-1].z)
		for i in row.size():
			var pt := row[i]
			st.set_color(Color(.5,.0,.0,.0))
			st.set_normal(Vector3.UP)
			st.set_tangent(Plane(0.,0.,-1.,1.))
			st.set_uv2(Vector2(0.,half))
			st.set_uv(Vector2((row[0].z+row[-1].z)*.5-pt.z,1203.-pt.x))
			st.add_vertex(pt)
			if j>0 and i>0:
				var b := j*row.size()+i
				var a := b-row.size()
				for k: int in [a-1,b-1,a,a,b-1,b]:
					st.add_index(k)
	return st.commit()


func _section(track: Node3D, label: String, mesh: Mesh, material: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name=label
	mi.mesh=mesh
	mi.material_override=material
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end=335.
	track.add_child(mi)


# The spacing changes at the two corners. Subdivide each physical bay
# rather than bridging across the gap at the mouth.
func _strip(st: SurfaceTool, a: Vector3, b: Vector3, inward: Vector3, profile: Array, s: float) -> void:
	for i in profile.size()-1:
		for key: int in [0,1,2,2,1,3]:
			var part: Vector2=profile[i+(1 if key>=2 else 0)]
			var p:=a if key%2==0 else b
			st.set_uv(Vector2(s+p.distance_to(a),part.y))
			st.set_normal(inward)
			st.add_vertex(p+inward*part.x+Vector3.UP*part.y)


func _barriers(track: Node3D) -> void:
	var steel:=SurfaceTool.new()
	var net:=SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	net.begin(Mesh.PRIMITIVE_TRIANGLES)
	var posts: Array[Transform3D]=[]
	var profile: Array[Vector2]=[Vector2.ZERO,Vector2(.075,.1)]
	for beam in 3:
		var y:=.1+.25*beam
		profile.append_array([Vector2(.125,y+.06),Vector2(.065,y+.125),Vector2(.125,y+.19),Vector2(.075,y+.25)])
	profile.append(Vector2(0.,.85))
	var wire: Array[Vector2]=[Vector2(-.16,.8),Vector2(-.16,2.94),Vector2(.098,3.27)]
	for k in sides.size():
		var edge:=sides[k]
		var station:=0.
		for j in edge.size()-1:
			var a:=edge[j]
			var b:=edge[j+1]
			var n:=(b-a).cross(Vector3.UP).normalized()*(1. if k==0 else -1.)
			_strip(steel,a,b,n,profile,station)
			_strip(net,a,b,n,wire,station)
			var count:=maxi(1,roundi(a.distance_to(b)*.25))
			var basis:=Basis(-n,Vector3.UP,(-n).cross(Vector3.UP))
			for i in range(1,count+1):
				posts.append(Transform3D(basis,a.lerp(b,float(i)/count)))
			station+=a.distance_to(b)
	_strip(net,sides[0][-1],sides[1][-1],Vector3.RIGHT,wire,0.)
	for i in range(1,4):
		var basis:=Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD)
		posts.append(Transform3D(basis,sides[0][-1].lerp(sides[1][-1],i*.25)))
	# Use the world-space street field on these rails. No lap UV exists
	# beyond the first few metres of the escape.
	var finish:=GuiaScenery._stand_finish(track,3)
	finish.set_shader_parameter("paint",Color("959ea5"))
	var poles:=TrackBuilder._multimesh("RunoffPosts",GuiaScenery._fence_post(),posts,finish)
	poles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	poles.visibility_range_end=266.
	track.add_child(poles)
	var wall: ShaderMaterial=track.get_meta("rail_material").duplicate()
	wall.set_shader_parameter("cast_weight",0.)
	_section(track,"RunoffBeams",steel.commit(),wall)
	_section(track,"RunoffWire",net.commit(),track.get_node("CatchFence").material_override)


func _terminal(track: Node3D) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_wrap(st)
	var left:=sides[0][-1]
	var right:=sides[1][-1]
	var rows: Array[Transform3D]=[]
	var white:=Color("e9e5d6")
	var red:=Color("b9232d")
	var step:=(right-left)/24.
	# Mechanically separate tyre bundles, alternating sleeves and straps.
	for i in 24:
		var p:=left+step*i
		var q:=p+step
		for j in 6:
			var hub:=(p+q)*.5+Vector3(-.315,.105+j*.2,0.)
			rows.append(Transform3D(Basis.IDENTITY,hub))
		var h:=Vector3.UP*.81
		var colour:=white if (i/3)%2==0 else red
		GuiaScenery._paint_quad(st,p,q,p+h,q+h,colour,i*.61,.61)
		if i%3==0:
			var strap:=p+Vector3(.016,0.,-.06)
			var top:=Vector3.UP*1.22
			var edge:=step*.156
			GuiaScenery._paint_quad(st,strap,strap+edge,strap+top,strap+edge+top,Color("254d82"),0.,.09)
			GuiaScenery._paint_quad(st,strap+top,strap+edge+top,strap+top+Vector3.LEFT*.65,strap+edge+top+Vector3.LEFT*.65,Color("244676"),0.,.09)
	var rubber:=GuiaScenery._stand_finish(track,3)
	rubber.set_shader_parameter("paint",Color("21242a"))
	var tube:=TorusMesh.new()
	tube.inner_radius=.10
	tube.outer_radius=.304
	tube.rings=16
	tube.ring_segments=8
	var tyres:=TrackBuilder._multimesh("RunoffTyres",tube,rows,rubber)
	tyres.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tyres.visibility_range_end=193.
	track.add_child(tyres)
	_section(track,"RunoffSleeves",st.commit(),track.get_node("LisboaMarkings").material_override)


func install(track: Node3D) -> void:
	var road: ShaderMaterial=track.get_meta("road_material")
	var light: Dictionary=track.get_meta("guia_light")
	road.set_shader_parameter("crown_map",light.city_horizon)
	road.set_shader_parameter("apron_sun",light.sun_channel)
	road.set_shader_parameter("open_limits",Vector2(left_s,right_s))
	_section(track,"RunoffRoad",_paving(),road)
	_barriers(track)
	_terminal(track)
	_notices(track)


func _notices(track: Node3D) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white:=Color("eee8d6")
	var ink:=Color("101825")
	var amber:=Color("ffc42e")
	var bases: Array[Transform3D]=[]
	var box:=BoxMesh.new()
	box.size=Vector3(.076,2.26,.076)
	# Measure to the tyre bundles, not to the braking point on the
	# timed road. Place these notices beyond the park-side rail.
	for metres in [100,50,25]:
		var edge:=sides[0]
		var x:=edge[-1].x+float(metres)
		var j:=1
		while edge[j].x>x:
			j+=1
		var anchor:=edge[j-1].lerp(edge[j],inverse_lerp(edge[j-1].x,edge[j].x,x))
		var normal:=Vector3(1.,0.,-.32).normalized()
		var right:=Vector3.UP.cross(normal)
		var pt:=anchor+Vector3(.0,2.16,.73)
		bases.append(Transform3D(Basis.IDENTITY,pt-Vector3.UP*1.03-normal*.08))
		_panel(st,pt,normal,2.09,1.12,ink)
		_panel(st,pt+normal*.007,normal,2.02,1.04,white)
		_panel(st,pt+normal*.013+Vector3.DOWN*.42,normal,2.02,.20,amber)
		var text:=TextMesh.new()
		text.text=str(metres)+" m"
		text.font_size=64
		text.pixel_size=.0091
		text.depth=0.
		var data:=text.surface_get_arrays(0)
		var points: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		for id: int in data[Mesh.ARRAY_INDEX]:
			var v:=points[id]
			st.set_normal(normal)
			st.set_color(ink)
			st.add_vertex(pt+normal*.024+right*v.x+Vector3.UP*(v.y+.12))
	# Opposite approaches look at different walls. The reverse driver
	# looks straight at the park rail, nearly edge-on to the hotel.
	if reverse:
		var start:=sides[0][0]
		var end:=sides[0][1]
		for i in 9:
			var a:=start.lerp(end,.175+i*.063)
			var b:=start.lerp(end,.175+(i+1)*.063)
			_turn_board(st,a,b,(b-a).cross(Vector3.UP).normalized(),ink,amber)
	else:
		for i in 12:
			var a:=sides[1][i]
			var b:=sides[1][i+1]
			_turn_board(st,a,b,_out((a+b)*.5),ink,amber)
	# Higher up the approach, drivers see a separate pair of arrows
	# well before the exit splits from the racing line.
	var facing:=Vector3(.05,0.,-1.).normalized() if reverse else Vector3(1.,0.,-.052).normalized()
	var dx:=Vector3.UP.cross(facing)
	var advance:=Vector3(-663.14,7.92,-331.12) if reverse else Vector3(-612.45,7.69,-288.88)
	_panel(st,advance,facing,3.96,1.85,white)
	_panel(st,advance+facing*.015,facing,3.87,1.764,ink)
	for side: float in [-1.,1.]:
		var p:=advance+facing*.034+dx*side*.91
		bases.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.,1.76,1.)),p-Vector3.UP*2.-facing*.14))
		_chevron(st,p,facing,-dx if reverse else dx,1.29,amber)
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_section(track,"RunoffSigns",st.commit(),mat)
	var legs:=TrackBuilder._multimesh("RunoffLegs",box,bases,track.get_node("RunoffPosts").material_override)
	legs.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	legs.visibility_range_end=250.
	track.add_child(legs)


func _turn_board(st: SurfaceTool, a: Vector3, b: Vector3, front: Vector3, ink: Color, amber: Color) -> void:
	var board:=(a+b)*.5+Vector3.UP*1.805+front*.075
	var width:=a.distance_to(b)
	_panel(st,board,front,width-.013,1.562,ink)
	for top: float in [-1.,1.]:
		_panel(st,board+front*.008+Vector3.UP*top*.731,front,width-.031,.041,amber)
	var across:=Vector3.UP.cross(front)
	_chevron(st,board+front*.026,front,-across if reverse else across,1.11,amber)


func _panel(st: SurfaceTool, centre: Vector3, n: Vector3, w: float, h: float, colour: Color) -> void:
	var dx:=Vector3.UP.cross(n)*w*.5
	var dy:=Vector3.UP*h*.5
	_quad(st,centre-dx-dy,centre+dx-dy,centre-dx+dy,centre+dx+dy,n,colour)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, colour: Color) -> void:
	st.set_normal(n)
	st.set_color(colour)
	for p: Vector3 in [a,b,c,c,b,d]:
		st.add_vertex(p)


# Continue the red and white cover around the curve. The inward return
# and the top cap share each corner. There is no post across the opening.
func _wrap(st: SurfaceTool) -> void:
	var edge:=sides[1]
	for i in SEGMENTS-1:
		var a:=edge[i]
		var b:=edge[i+1]
		var p:=_out(a)
		var q:=_out(b)
		for k in 2:
			var t:=k*.5
			var u:=t+.5
			var lo:=a.lerp(b,t)
			var hi:=a.lerp(b,u)
			var m:=p.lerp(q,t)
			var n:=p.lerp(q,u)
			var colour:=Color("dedad1") if k==0 else Color("ad2026")
			var h:=Vector3.UP*.87
			var l:=lo+m*.17
			var r:=hi+n*.17
			GuiaScenery._paint_quad(st,l,r,l+h,r+h,colour,i*2.+k,1.)
			GuiaScenery._paint_quad(st,l+h,r+h,lo-m*.09+h,hi-n*.09+h,colour,i*2.+k,1.)


func _out(p: Vector3) -> Vector3:
	var n:=(Vector2(p.x,p.z)-HOTEL)/(RADII*RADII)
	return Vector3(n.x,0.,n.y).normalized()


func _chevron(st: SurfaceTool, p: Vector3, normal: Vector3, direction: Vector3, size: float, colour: Color) -> void:
	var x:=direction*size
	for up: float in [-1.,1.]:
		var a:=p+x*.62
		var b:=p-x*.034+Vector3.UP*(size*.592*up)
		_quad(st,a,b,a-x*.573,b-x*.573,normal,colour)
