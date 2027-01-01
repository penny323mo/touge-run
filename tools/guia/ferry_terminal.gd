extends "res://tools/guia/street_mesh.gd"
## Terminal Marítimo do Porto Exterior. OSM plan in the district's XZ grid.
## Surveyed bends and ends are retained. Sections, elevations, grids, harbour
## furniture and the stationary traffic are reconstructed from exterior views.
const CORNER := Vector2(957.03,-628.07)
const BAY := Vector2(-.77008,.63795)
const SEA := Vector2(.63795,.77008)
const PORCELAIN := Color("edece6",.794)
const TILE := Color("d1d4cd",.794)
const CONCRETE := Color("b7b7b0",.795)
const SHADOW := Color("747673")
const CURTAIN := Color("255261",.95)
const MINT := Color("73adb1",.95)
const INK := Color("1c333e")
const STEEL := Color("afbec0",.652)
const WHITE := Color("e4e5df")
const RUBY := Color("843537")
const TARMAC := Color("595b5d")
const PAINT := Color("e6e2cd")
const GRASS := Color("78834b")
const PATH := 10.18
const SLIP := 2.77


func build(cells: Dictionary) -> void:
	_cell(cells,0)
	_atrium()
	_cell(cells,1)
	_piers()
	_heliport()
	_cell(cells,2)
	_dropoff()
	_cell(cells,3)
	_concourse()
	_cell(cells,4)
	_quayside()
	_cell(cells,5)
	_forecourt()


func _cell(cells: Dictionary,id: int) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(117,id)]=st


func _p(x: float,z: float) -> Vector2:
	return CORNER+BAY*x+SEA*z


func _slab(x0: float,x1: float,z0: float,z1: float,lo: float,hi: float,paint: Color) -> void:
	_beam(_p(x0,(z0+z1)*.5),_p(x1,(z0+z1)*.5),lo,lo,z1-z0,hi-lo,paint)


func _rod(a: Vector2,b: Vector2,ya: float,yb: float,r: float,paint: Color) -> void:
	writer._tube(st,_xyz(a,ya),_xyz(b,yb),r,paint)


func _skin(a: Vector2,b: Vector2,lo: float,hi: float,paint: Color) -> void:
	_quad(_xyz(a,lo),_xyz(b,lo),_xyz(b,hi),_xyz(a,hi),paint)


func _face(a: Vector3,b: Vector3,c: Vector3,paint: Color) -> void:
	st.set_normal((c-a).cross(b-a).normalized())
	st.set_color(paint)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _pad(loop: PackedVector2Array,y: float,paint: Color,edge: Color) -> void:
	if Geometry2D.is_polygon_clockwise(loop):
		loop.reverse()
	var idx := Geometry2D.triangulate_polygon(loop)
	if idx.is_empty():
		push_error("Invalid harbour apron polygon")
		writer.failed=true
		return
	for i in range(0,idx.size(),3):
		_face(_xyz(loop[idx[i]],y),_xyz(loop[idx[i+1]],y),_xyz(loop[idx[i+2]],y),paint)
	for i in loop.size():
		_skin(loop[i],loop[(i+1)%loop.size()],1.35,y,edge)


# Two deep, open archivolts straddle the diagonal upper-level vehicle lane.
# Keep a broad masonry haunch over each opening for the terminal names.
func _arch(c: Vector2,n: Vector2,chinese: bool) -> void:
	var u := Vector2(n.y,-n.x)
	var depth := n*2.22
	for side: float in [-1.,1.]:
		var post := c+u*side*14.84
		_beam(post,post-depth,2.30,2.30,4.49,17.84,PORCELAIN)
		_beam(post+n*.12,post-depth,2.24,2.24,4.68,.97,CONCRETE)
	var prev := c-u*12.60
	var height := 8.33
	for i in range(1,19):
		var angle := PI*i/18.
		var p := c-u*cos(angle)*12.60
		var h := 8.33+6.97*sin(angle)
		_quad(_xyz(p,h),_xyz(prev,height),_xyz(prev,20.14),_xyz(p,20.14),PORCELAIN)
		_quad(_xyz(prev-depth,height),_xyz(p-depth,h),_xyz(p-depth,20.14),_xyz(prev-depth,20.14),TILE)
		_quad(_xyz(prev,height),_xyz(p,h),_xyz(p-depth,h),_xyz(prev-depth,height),CONCRETE)
		prev=p
		height=h
	_beam(c-u*17.18-depth*.46,c+u*17.18-depth*.46,20.14,20.14,2.64,.36,WHITE)
	var label := "外 港 客 運 碼 頭" if chinese else "Terminal Marítimo"
	writer._letter(st,c,n,17.92,.067,label,INK,4.70 if chinese else 3.86,3.65 if chinese else 3.28,740)
	for j in 4:
		var spot := c+u*(-11.25+7.5*j)
		_rod(spot,spot+n*1.02,20.4,20.67,.07,STEEL)
		_beam(spot+n*1.02-u*.37,spot+n*1.02+u*.37,20.57,20.57,.39,.24,INK)


func _atrium() -> void:
	_slab(-5.7,123.4,-6.3,123.9,1.22,2.97,CONCRETE)
	_slab(11.66,123.45,11.66,123.88,2.85,18.30,CURTAIN)
	_slab(9.5,123.4,9.5,123.9,17.58,18.60,PORCELAIN)
	_slab(11.2,123.3,11.2,123.9,9.37,10.11,TILE)
	_arch(_p(17.,0.),-SEA,true)
	_arch(_p(0.,17.),-BAY,false)
	for k in 2:
		var u := BAY if k==0 else SEA
		var v := SEA if k==0 else BAY
		# Recessed two-storey entrance, pillars and canopy. The near portal
		# at x=44.25 receives the final span of the covered footbridge.
		var a := CORNER+u*33.96
		var b := CORNER+u*123.36
		_beam(a+v*5.68,b+v*5.68,16.63,16.63,12.31,1.97,TILE)
		_beam(a+v*5.92,b+v*5.92,9.47,9.47,12.21,.71,PORCELAIN)
		_beam(a-v*.45,b-v*.45,17.93,17.93,.48,.74,PORCELAIN)
		if k==0:
			_beam(a+v*.78,a+v*.78+u*8.27,10.18,10.18,.16,.99,STEEL)
			_beam(a+v*.78+u*12.27,b+v*.78,10.18,10.18,.16,.99,STEEL)
		else:
			_beam(a+v*.78,b+v*.78,10.18,10.18,.16,.99,STEEL)
		for j in 10:
			var c := a.lerp(b,(j+.5)/10.)
			var foot := c+v*1.44
			_beam(foot-u*.51,foot+u*.51,2.95,2.95,1.46,13.71,PORCELAIN)
			_beam(c+v*11.38-u*.17,c+v*11.38+u*.17,3.,3.,.58,13.74,STEEL)
		for j in 7:
			var post := CORNER+u*(13.56+j*3.24)+v*11.44
			_beam(post-u*.10,post+u*.10,3.,3.,.39,14.61,STEEL)
		for j in 3:
			var lamp := CORNER+u*(17.9+j*6.5)+v*9.31
			_lamp(lamp-u*1.13,lamp+u*1.13,17.33,17.33,.38,.26)
	# Quarter-circle sight lines expose the daylight lantern above both arches.
	var hub := _p(28.72,28.72)
	for j in 16:
		var a := Vector2.from_angle(TAU*j/16.)
		var b := Vector2.from_angle(TAU*(j+1)/16.)
		_skin(hub+a*16.5,hub+b*16.5,18.49,20.36,TILE)
		var p := hub+a*16.5
		var q := hub+b*16.5
		var y := 20.36
		for k in [1,2,3]:
			var t: float = k*PI/8.
			var r := hub+a*16.5*cos(t)
			var s := hub+b*16.5*cos(t)
			var h := 20.36+6.65*sin(t)
			_quad(_xyz(p,y),_xyz(q,y),_xyz(s,h),_xyz(r,h),MINT if j%3 else CURTAIN)
			if j%2==0:
				_rod(p,r,y+.07,h+.07,.146,WHITE)
			p=r
			q=s
			y=h
		_face(_xyz(p,y),_xyz(q,y),_xyz(hub,27.01),MINT)
		if j%2==0:
			_rod(p,hub,y+.07,27.08,.146,WHITE)


# Narrow side galleries sit on a solid pier. The recessed floor-to-ceiling
# panes are separated by structural blades, transom lights and deep fascias.
func _gallery_wall(a: Vector2,b: Vector2,bays: int,top: float,detail := true) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var p := a+n*.04
	var q := b+n*.04
	_skin(p,q,3.57,top-.38,CURTAIN)
	var sill := 8.36 if top>14. else 6.67
	for h: float in [3.06,sill,top-3.51,top-1.14]:
		_beam(p+n*.17,q+n*.17,h,h,.84,.77 if h<9. else 1.22,PORCELAIN)
	for j in bays:
		var c := p.lerp(q,(j+.5)/bays)
		var w := minf(1.77,a.distance_to(b)*.27/bays)
		if not detail:
			_skin(c+n*.11-u*w*.5,c+n*.11+u*w*.5,3.12,top,TILE)
			continue
		_beam(c-u*w*.5,c+u*w*.5,3.12,3.12,1.11,top-3.12,TILE)
		if j%4==0:
			continue
		var v := u*a.distance_to(b)/bays
		for k: float in [-.29,.29]:
			var mullion := c+v*k+n*.075
			_skin(mullion-u*.115,mullion+u*.115,sill+.64,top-3.4,STEEL)


func _piers() -> void:
	# The perpendicular wings follow the long returns of 709236761.
	_slab(122.89,147.43,-98.64,148.05,2.22,16.20,INK)
	_slab(-66.58,122.91,123.57,148.05,2.18,16.17,INK)
	_slab(-107.64,-66.54,131.12,148.06,2.18,14.06,CONCRETE)
	_slab(122.33,148.12,-99.08,148.54,16.20,16.88,PORCELAIN)
	_slab(-67.19,122.32,122.8,148.54,16.17,16.84,PORCELAIN)
	_gallery_wall(_p(122.89,-98.64),_p(122.89,11.),14,16.2)
	_gallery_wall(_p(147.43,148.05),_p(147.43,-98.64),22,16.2,false)
	_gallery_wall(_p(147.43,-98.64),_p(122.89,-98.64),3,16.2)
	_gallery_wall(_p(11.,123.57),_p(-66.58,123.57),8,16.17,false)
	_gallery_wall(_p(-66.58,148.05),_p(122.91,148.05),16,16.17,false)
	# Closer, lower service finger and stair-head, not an extension of the
	# full roof. The gap beneath the projecting weather hood stays open.
	_slab(130.65,143.04,-123.14,-98.55,2.46,11.81,CURTAIN)
	_slab(129.85,143.78,-124.17,-98.26,11.81,12.64,PORCELAIN)
	_slab(135.26,142.04,-105.95,-100.63,12.64,14.02,TILE)
	_gallery_wall(_p(143.04,-123.14),_p(130.65,-123.14),3,11.81)
	_gallery_wall(_p(130.65,-123.14),_p(130.65,-98.67),4,11.81)
	_gallery_wall(_p(143.04,-98.67),_p(143.04,-123.14),4,11.81)
	_slab(129.37,144.11,-126.37,-123.55,7.14,7.57,WHITE)
	for x: float in [130.15,143.29]:
		_rod(_p(x,-125.53),_p(x,-125.53),2.93,7.15,.23,STEEL)


func _heliport() -> void:
	# A clear air gap, exposed lattice edge and white bearing columns are
	# visible from the bend. The occupied storeys do not fill the gap.
	_slab(52.,148.49,-.65,124.51,27.23,27.96,Color("51726d"))
	_slab(-.55,51.99,59.,124.52,27.23,27.96,Color("51726d"))
	for side: Array in [[_p(148.5,-.65),_p(52.,-.65),11],[_p(52.,-.65),_p(52.,58.99),7],
			[_p(52.,58.99),_p(-.55,58.99),6],[_p(-.55,58.99),_p(-.55,124.5),7],
			[_p(148.5,124.5),_p(148.5,-.65),13]]:
		var a: Vector2=side[0]
		var b: Vector2=side[1]
		var count: int=side[2]
		_beam(a,b,27.1,27.1,.71,.95,WHITE)
		_beam(a,b,24.54,24.54,.49,.37,STEEL)
		for j in count:
			var p := a.lerp(b,j/float(count))
			var q := a.lerp(b,(j+1)/float(count))
			var mid := (p+q)*.5
			_rod(p,mid,27.28,24.72,.18,WHITE)
			_rod(q,mid,27.28,24.72,.18,WHITE)
			if j%2==0:
				var support := mid.move_toward(_p(84.,70.),3.45)
				_rod(support,support,16.57,25.28,.83,TILE)
				_beam(mid,support,24.46,24.46,1.32,.82,WHITE)
				_rod(support,support,25.28,27.34,.56,TILE)



# A mitred deck at each surveyed change in direction, including the tight
# hairpin under the pedestrian connection. All points are centreline levels.
func _axes(line: PackedVector2Array) -> PackedVector2Array:
	var axes := PackedVector2Array()
	for j in line.size():
		var a := line[maxi(j-1,0)].direction_to(line[j])
		var b := line[j].direction_to(line[mini(j+1,line.size()-1)])
		var u := (a+b)/(1.+a.dot(b))
		axes.append(Vector2(-u.y,u.x))
	return axes


func _strip(a: Vector2,b: Vector2,v: Vector2,w: Vector2,ya: float,yb: float,half: float,thick: float,paint: Color,edge: Color) -> void:
	var p := _xyz(a-v*half,ya)
	var q := _xyz(b-w*half,yb)
	var r := _xyz(b+w*half,yb)
	var s := _xyz(a+v*half,ya)
	var h := Vector3.UP*thick
	_quad(p,q,r,s,paint)
	_quad(s-h,r-h,q-h,p-h,SHADOW)
	_quad(p-h,q-h,q,p,edge)
	_quad(r-h,s-h,s,r,edge)


func _dropoff() -> void:
	# Ways 183803724, 519408219, 297728727, 713090285. At the first node
	# the return joins 183803723 flush at 2.44 m. Do not extend a wall
	# across the through street or fill the hole in the curved ramp.
	var line := PackedVector2Array([Vector2(854.75,-653.75),Vector2(850.32,-652.73),Vector2(846.49,-650.33),
		Vector2(843.66,-646.79),Vector2(842.18,-642.52),Vector2(842.20,-638.00),Vector2(843.71,-633.73),
		Vector2(846.55,-630.18),Vector2(850.4,-627.77),Vector2(854.72,-627.02),Vector2(880.95,-624.53),
		Vector2(908.53,-621.92),Vector2(935.50,-619.36),Vector2(972.88,-615.81),Vector2(1003.52,-612.90),
		Vector2(1035.48,-609.87),Vector2(1067.16,-606.88),Vector2(1086.57,-609.),Vector2(1103.67,-617.02),
		Vector2(1111.79,-623.43)])
	var h := PackedFloat32Array([2.44,2.77,3.12,3.46,3.79,4.13,4.47,4.81,5.15,5.48,7.46,9.54,
		9.89,9.89,9.4,7.09,4.8,3.50,2.94,2.66])
	var axes := _axes(line)
	for i in range(1,line.size()):
		var a := line[i-1]
		var b := line[i]
		var v := axes[i-1]
		var w := axes[i]
		var ya := h[i-1]
		var yb := h[i]
		_strip(a,b,v,w,ya,yb,3.99,.68,TARMAC,CONCRETE)
		_strip(a,b,v,w,ya-.67,yb-.67,2.73,.71,SHADOW,CONCRETE)
		for s: float in [-1.,1.]:
			var p := a+v*3.76*s
			var q := b+w*3.76*s
			_strip(p,q,v,w,ya+.26,yb+.26,.235,.30,TILE,TILE)
			_rod(p,q,ya+1.08,yb+1.08,.086,RUBY)
			_quad(_xyz(p,ya+.55),_xyz(q,yb+.55),_xyz(q,yb+.67),_xyz(p,ya+.67),RUBY)
			var cnt := maxi(1,roundi(a.distance_to(b)/4.65))
			for k in cnt:
				var post := p.lerp(q,float(k)/cnt)
				var y := lerpf(ya,yb,float(k)/cnt)
				var half := a.direction_to(b)*.085
				_skin(post-half,post+half,y+.22,y+1.09,RUBY)
			if i<7 or i>16:
				_beam(a+v*2.42*s,b+w*2.42*s,ya-4.4,yb-4.4,.48,3.11,CONCRETE)
		if i in [6,9,10,11,12,13,14,15,16]:
			var n := w.normalized()
			_beam(b-n*.82,b+n*.82,1.24,1.24,1.18,yb-2.84,CONCRETE)
			_beam(b-n*2.43,b+n*2.43,yb-1.69,yb-1.69,1.26,.35,TILE)
	# Continue the flat approach to the same junction as the existing ramp.
	var tie := PackedVector2Array([line[0],Vector2(931.92,-646.44),Vector2(977.31,-642.13),
		Vector2(1077.85,-632.63),Vector2(1093.13,-634.39),Vector2(1101.27,-641.08),Vector2(1115.68,-662.92)])
	var axis := _axes(tie)
	for i in range(1,tie.size()):
		_strip(tie[i-1],tie[i],axis[i-1],axis[i],2.44 if i==1 else 2.68,2.68,4.12,.88,TARMAC,CONCRETE)


func _concourse() -> void:
	# Continue way 22988114 from the existing western landing over the
	# terminal forecourt to the upper doorstep. Match the other roof profile.
	var line := PackedVector2Array([Vector2(736.30,-654.23),Vector2(791.63,-639.96),
		Vector2(843.48,-621.42),Vector2(910.31,-615.01),Vector2(924.30,-598.22)])
	var axes := _axes(line)
	for i in range(1,line.size()):
		var a := line[i-1]
		var b := line[i]
		var v := axes[i-1]
		var w := axes[i]
		_strip(a,b,v,w,PATH,PATH,1.67,.58,CONCRETE,TILE)
		_strip(a,b,v,w,PATH+3.06,PATH+3.06,1.69,.14,WHITE,WHITE)
		var count := ceili(a.distance_to(b)/4.95)
		for s: float in [-1.,1.]:
			var p := a+v*1.55*s
			var q := b+w*1.55*s
			_rod(p,q,PATH+.96,PATH+.96,.08,STEEL)
			_rod(p,q,PATH-.035,PATH-.035,.14,WHITE)
			_rod(p,q,PATH+2.87,PATH+2.87,.14,WHITE)
			for j in count:
				var k := p.lerp(q,float(j)/count)
				var f := p.lerp(q,float(j+1)/count)
				if i==1 or j%2==0:
					_rod(k,k,PATH-.06,PATH+2.97,.104,WHITE)
				if s<0.:
					_rod(k,f,PATH+.02,PATH+2.9,.087,WHITE)
					_rod(k,f,PATH+2.9,PATH+.02,.087,WHITE)
				else:
					# The far lattice stays legible through the near one.
					_quad(_xyz(k,PATH-.07),_xyz(f,PATH+2.81),_xyz(f,PATH+2.99),_xyz(k,PATH+.11),WHITE)
					_quad(_xyz(k,PATH+2.81),_xyz(f,PATH-.07),_xyz(f,PATH+.11),_xyz(k,PATH+2.99),WHITE)
		# Piers fall in the paved margins, not in the return lanes.
		for t: float in [[.44,.90],[.38,.92],[.32,.66,1.],[.79]][i-1]:
			var p := a.lerp(b,t)
			var n := v.lerp(w,t).normalized()
			_beam(p-n*.48,p+n*.48,1.18,1.18,.96,7.99,CONCRETE)
			_beam(p-n*1.53,p+n*1.53,9.15,9.15,1.09,.49,TILE)
			_beam(p-n*.75,p+n*.75,1.23,1.23,1.59,2.16,SHADOW)



func _quayside() -> void:
	# Continuous cutwater around 962836649. The blue inlet between the
	# finger and the works remains open all the way to the retaining wall.
	var quay := PackedVector2Array()
	for q: Vector2 in [Vector2(-.5,123.45),Vector2(109.5,4.),Vector2(122.7,0.),Vector2(123.1,-86.),
			Vector2(127.6,-94.7),Vector2(131.5,-113.),Vector2(133.5,-126.1),Vector2(135.7,-133.7),
			Vector2(148.6,-133.7),Vector2(151.8,-132.),Vector2(153.2,-128.8),Vector2(154.6,-42.5),
			Vector2(152.,143.4),Vector2(150.5,146.6),Vector2(147.4,148.2),Vector2(-124.7,148.1),
			Vector2(-124.7,139.),Vector2(-103.7,139.1),Vector2(-103.6,131.2),Vector2(-74.5,131.2),
			Vector2(-74.5,123.4)]:
		quay.append(_p(q.x,q.y))
	_pad(quay,2.96,CONCRETE,Color("737875"))
	var coast := PackedVector2Array([Vector2(721.45,-632.33),Vector2(749.22,-647.85),
		Vector2(761.89,-646.72),Vector2(766.43,-645.02),Vector2(783.68,-631.21),Vector2(798.42,-619.59),
		Vector2(807.38,-615.74),Vector2(860.17,-610.20),Vector2(910.19,-607.43)])
	for i in range(1,coast.size()):
		var a := coast[i-1]
		var b := coast[i]
		_beam(a,b,1.41,1.41,.97,1.69,SHADOW)
		_beam(a,b,3.10,3.10,1.06,.21,TILE)
		if i>3 and i<7:
			continue
		_rod(a,b,4.17,4.17,.073,STEEL)
		_rod(a,b,3.75,3.75,.05,STEEL)
		var count := ceili(a.distance_to(b)/4.86)
		for j in count:
			var p := a.lerp(b,float(j)/count)
			_rod(p,p,3.28,4.18,.065,STEEL)
	_rod(coast[0],coast[0],3.28,4.18,.065,STEEL)
	# A short slip with fenders and piles, attached to the western gallery.
	_slab(152.,161.57,-124.,-92.,1.67,2.98,CONCRETE)
	_slab(153.3,161.94,-124.32,-123.65,2.73,3.17,TILE)
	for j in 6:
		var z := -122.5+j*5.7
		_slab(161.38,161.94,z-.54,z+.54,1.31,3.37,DARK)
		_rod(_p(160.76,z),_p(160.76,z),2.94,3.31,.19,INK)
		_rod(_p(160.76,z-.28),_p(160.76,z+.28),3.33,3.33,.138,INK)
	for z: float in [-121.,-98.]:
		_beam(_p(159.5,z),_p(163.69,z),2.95,4.32,1.82,.18,STEEL)
		for s: float in [-.86,.86]:
			_rod(_p(159.5,z+s),_p(163.69,z+s),4.03,5.4,.068,WHITE)
			_rod(_p(159.5,z+s),_p(159.5,z+s),3.08,4.04,.06,WHITE)
			_rod(_p(163.69,z+s),_p(163.69,z+s),4.35,5.4,.06,WHITE)
	_hydrofoil()


# Original unbranded red/white harbour craft at the waterline, no running
# wake. Each panel follows its own flared/raked section through the bow.
func _hydrofoil() -> void:
	var red := Color("b93834")
	var nose := Color("df513e")
	var hull := [Vector3(1.47,1.09,.83),Vector3(2.06,3.63,.88),Vector3(3.37,4.44,.99),
		Vector3(4.29,4.61,1.),Vector3(4.51,4.54,.99),Vector3(4.83,3.81,.87),
		Vector3(6.20,3.55,.81),Vector3(6.67,3.34,.79),Vector3(6.99,2.96,.77)]
	var paints := [INK,red,red,WHITE,nose,INK,WHITE,red]
	var prev := PackedVector3Array()
	for k in hull.size():
		var level: Vector3=hull[k]
		var frame := PackedVector3Array()
		for v: Vector2 in [Vector2(-.91,16.),Vector2(-1.,10.),Vector2(-1.,-8.),Vector2(-.76,-13.),
				Vector2(-.25,-16.42),Vector2(.25,-16.42),Vector2(.76,-13.),Vector2(1.,-8.),
				Vector2(1.,10.),Vector2(.91,16.)]:
			frame.append(_xyz(_p(166.99+v.x*level.y,-109.+v.y*level.z),level.x))
		if k>0:
			for i in frame.size():
				var j := (i+1)%frame.size()
				_quad(prev[j],prev[i],frame[i],frame[j],paints[k-1])
		prev=frame
	var centre := _xyz(_p(166.99,-109.),7.18)
	for j in prev.size():
		_face(prev[(j+1)%prev.size()],prev[j],centre,WHITE)
	for s: float in [-1.,1.]:
		for j in 7:
			var p := _p(166.99+s*3.87,-115.+j*2.34)
			_rod(p,p-BAY*s*.26+SEA*.28,4.78,6.25,.083,WHITE)
	_slab(164.58,169.41,-117.81,-112.36,6.92,7.52,WHITE)
	_slab(164.82,169.17,-117.67,-112.51,7.52,8.54,CURTAIN)
	_slab(164.54,169.44,-117.95,-112.32,8.54,8.83,WHITE)
	_rod(_p(166.99,-114.),_p(166.99,-114.),8.72,10.8,.13,WHITE)
	_rod(_p(165.83,-114.),_p(168.14,-114.),10.61,10.61,.145,WHITE)
	_slab(165.47,168.50,-104.,-98.,6.97,7.62,red)



func _forecourt() -> void:
	# A paved transfer area behind the pit exit. Kerbs face the service
	# streets, leaving the continuous race shoulder and pit apron alone.
	_pad(PackedVector2Array([Vector2(835.42,-700.04),Vector2(868.41,-704.52),
		Vector2(875.62,-696.17),Vector2(926.03,-690.56),Vector2(956.32,-676.57),
		Vector2(955.24,-646.81),Vector2(866.22,-655.18),Vector2(822.74,-658.12),
		Vector2(819.29,-682.15)]),SLIP,TARMAC,SHADOW)
	_pad(PackedVector2Array([Vector2(753.16,-668.87),Vector2(763.82,-671.25),
		Vector2(780.17,-674.49),Vector2(793.02,-682.47),Vector2(805.71,-680.58),
		Vector2(817.45,-666.35),Vector2(836.48,-662.63),Vector2(837.73,-649.66),
		Vector2(836.48,-621.75),Vector2(810.37,-616.92),Vector2(797.71,-621.06),
		Vector2(766.43,-645.02),Vector2(749.22,-647.85),Vector2(721.45,-632.33),
		Vector2(718.11,-636.57),Vector2(745.44,-655.85)]),2.71,TARMAC,SHADOW)
	_pad(PackedVector2Array([Vector2(855.1,-650.26),Vector2(912.,-644.71),Vector2(966.,-636.96),
		Vector2(996.,-614.39),Vector2(965.25,-602.26),Vector2(910.19,-607.43),
		Vector2(860.17,-610.2),Vector2(836.,-615.73),Vector2(831.,-638.2)]),2.70,CONCRETE,SHADOW)
	# The tip of 46510019 is a planted teardrop. The other beds break
	# around the service loop and short access roads instead of blocking them.
	_pad(PackedVector2Array([Vector2(792.32,-664.92),Vector2(789.19,-671.08),
		Vector2(791.70,-676.92),Vector2(796.77,-679.1),Vector2(802.22,-677.35),
		Vector2(808.20,-668.17),Vector2(815.13,-662.48),Vector2(829.54,-659.13),
		Vector2(826.54,-655.43),Vector2(806.77,-659.)]),3.01,GRASS,CONCRETE)
	_pad(PackedVector2Array([Vector2(812.60,-692.82),Vector2(817.84,-690.51),
		Vector2(824.11,-683.05),Vector2(824.20,-674.79),Vector2(826.54,-666.12),
		Vector2(818.28,-669.21),Vector2(809.29,-682.88),Vector2(803.17,-685.27)]),3.15,GRASS,CONCRETE)
	_pad(PackedVector2Array([Vector2(775.99,-675.83),Vector2(782.62,-679.34),
		Vector2(782.34,-671.92),Vector2(781.69,-669.65),Vector2(767.43,-674.12),
		Vector2(762.20,-676.43),Vector2(764.09,-677.88)]),3.17,GRASS,CONCRETE)
	# Shuttle bays lie between 206824125 and the two short service loops.
	var bus_a := Vector2(837.41,-694.32)
	var bus_b := Vector2(885.15,-689.81)
	var u := bus_a.direction_to(bus_b)
	var v := Vector2(-u.y,u.x)
	_shelter(bus_a,bus_b)
	_coach(bus_a+u*6.04-v*3.98,-u,Color("237b80"))
	_coach(bus_a+u*20.08-v*3.98,-u,Color("ae3947"))
	_coach(bus_a+u*35.62-v*3.98,-u,Color("d79236"))
	for t: float in [0.,13.26,27.23,43.03]:
		var at := bus_a+u*t
		_beam(at-v*1.62,at-v*5.8,SLIP+.008,SLIP+.008,.105,.019,PAINT)
	for pair: Array in [[Vector2(789.68,-670.58),Vector2(792.54,-676.51)],
			[Vector2(792.54,-676.51),Vector2(797.07,-678.47)],[Vector2(797.07,-678.47),Vector2(801.66,-676.75)],
			[Vector2(813.1,-691.73),Vector2(819.73,-685.82)],[Vector2(819.73,-685.82),Vector2(823.1,-676.94)],
			[Vector2(821.79,-670.68),Vector2(817.45,-674.75)],[Vector2(770.84,-674.39),Vector2(781.1,-670.93)]]:
		_beam(pair[0],pair[1],2.92,2.92,1.02,1.03,Color("485b30"))
	for p: Vector2 in [Vector2(814.82,-687.36),Vector2(821.69,-679.04),Vector2(797.38,-673.71),
			Vector2(778.87,-673.73),Vector2(810.93,-663.07),Vector2(866.69,-682.38)]:
		_palm(p,7.48+sin(p.x)*1.38)
	for p: Vector2 in [Vector2(802.93,-670.19),Vector2(818.39,-681.38),Vector2(834.01,-694.16),
			Vector2(858.15,-685.29),Vector2(776.51,-673.96),Vector2(754.28,-650.65)]:
		_lantern(p)


func _shelter(a: Vector2,b: Vector2) -> void:
	var u := a.direction_to(b)
	var n := Vector2(-u.y,u.x)
	_beam(a-u*.79,b+u*.79,2.01,2.01,3.48,1.02,TILE)
	var rib := PackedVector2Array([Vector2(-2.16,6.07),Vector2(-1.36,6.75),Vector2(-.52,7.04),
		Vector2(.49,7.02),Vector2(1.43,6.7),Vector2(2.11,6.03)])
	for k in range(1,rib.size()):
		var x := rib[k-1]
		var y := rib[k]
		_quad(_xyz(a+n*x.x,x.y),_xyz(b+n*x.x,x.y),_xyz(b+n*y.x,y.y),_xyz(a+n*y.x,y.y),MINT)
	for s: float in [-1.,1.]:
		_beam(a+n*2.11*s,b+n*2.11*s,5.88,5.88,.17,.25,WHITE)
	for i in 9:
		var p := a.lerp(b,float(i)/8.)
		_rod(p+n*.96,p+n*.96,3.02,6.76,.123,STEEL)
		_rod(p+n*.96,p-n*1.36,5.26,6.78,.093,WHITE)
		for j in range(1,rib.size()):
			var x := rib[j-1]
			var y := rib[j]
			_rod(p+n*x.x,p+n*y.x,x.y,y.y,.072,WHITE)
		if i%2==0:
			_lamp(p-n*1.21,p+n*.61,6.51,6.51,.22,.13)


func _coach(c: Vector2,u: Vector2,paint: Color) -> void:
	var v := Vector2(u.y,-u.x)
	var a := c-u*5.65
	var b := c+u*5.65
	var y := SLIP
	_beam(a,b,y+.38,y+.38,2.49,.98,paint)
	_beam(a+u*.06,b-u*.26,y+1.36,y+1.36,2.44,1.62,INK)
	_beam(a+u*.08,b-u*.26,y+2.98,y+2.98,2.42,.26,paint)
	_beam(c-u*2.94,c+u*.46,y+3.24,y+3.24,1.68,.21,STEEL)
	_quad(_xyz(b+v*1.21,y+1.33),_xyz(b-v*1.21,y+1.33),_xyz(b-v*1.21-u*.25,y+3.03),_xyz(b+v*1.21-u*.25,y+3.03),CURTAIN)
	_beam(b-u*.11,b+u*.066,y+.47,y+.47,2.48,.23,DARK)
	for s: float in [-1.,1.]:
		var n := v*s
		_beam(a+n*1.26,b+n*1.26,y+1.12,y+1.12,.046,.21,WHITE)
		_beam(b+n*.68,b+n*1.05,y+.81,y+.81,.078,.21,LIGHT)
		_beam(b-u*.24+n*1.23,b-u*.24+n*1.44,y+2.09,y+2.09,.22,.48,DARK)
		for i in 6:
			var k := a+u*(1.23+i*1.65)+n*1.23
			_skin(k-u*s*.063,k+u*s*.063,y+1.38,y+2.98,METAL)
		for j: float in [-3.35,3.41]:
			var hub := _xyz(c+u*j+n*1.31,y+.5)
			for k in 8:
				var t := TAU*k/8.
				var f := t+TAU/8.
				var l := _xyz(u*cos(t),sin(t))*.5
				var r := _xyz(u*cos(f),sin(f))*.5
				if s<0.:
					_face(hub,hub+r,hub+l,DARK)
				else:
					_face(hub,hub+l,hub+r,DARK)
			_rod(c+u*j+n*1.23,c+u*j+n*1.36,y+.50,y+.50,.22,STEEL)


func _palm(p: Vector2,h: float) -> void:
	var q := p+Vector2.from_angle(p.x)*.56
	_rod(p,q,2.53,2.88+h,.208,Color("82684e"))
	var crown := _xyz(q,2.88+h)
	# Stagger the leaf scars around the stem. Blades sag from a raised
	# centre rib and split before the tip, rather than four straight fins.
	_rod(q,q,2.06+h,2.94+h,.323,Color("6e5332"))
	for j in 15:
		var u := Vector2.from_angle(j*2.39996+p.y)
		var heading := _xyz(u,0.)
		var v := _xyz(Vector2(u.y,-u.x),0.)
		var age := j/14.
		var span := 3.47-1.77*age*age+.12*sin(p.y+j)
		var rise := -2.11+4.46*age+.22*sin(j*1.66+p.x)
		var clump := crown+Vector3.UP*(age-.5)*.32
		var paint := Color("314527").lerp(Color("90974b"),age*.83)
		var sway := .28*cos(j*4.77+p.y)
		for k in 4:
			var t := .95*k/4.
			var t2 := .95*(k+1)/4.
			var a := clump+heading*(t*span)+v*(sway*t*t)+Vector3.UP*(rise*t+4.82*t*(1.-t))
			var b := clump+heading*(t2*span)+v*(sway*t2*t2)+Vector3.UP*(rise*t2+4.82*t2*(1.-t2))
			for side: float in [-1.,1.]:
				var mid := (t+t2)*.5
				var r := .11+.32*sin(mid*PI)
				var sweep := heading*(.25+.14*mid)+v*(side*r)-Vector3.UP*(.12+.37*mid)
				var shade := paint.darkened(.052*(1.+side)+.047*cos(p.x+j+k))
				var tooth := b+sweep*(.69 if k==3 else 1.)
				# check_grid.py clips the full 4.65 m footprint against the bridges.
				for x: Vector3 in [a,b,tooth,a+sweep*.94]:
					assert(Vector2(x.x,x.z).distance_to(p)<4.65)
				if side>0.:
					_face(a,b,tooth,shade)
					_face(a,tooth,a+sweep*.94,shade.darkened(.063))
				else:
					_face(a,tooth,b,shade)
					_face(a,a+sweep*.94,tooth,shade.darkened(.063))


func _lantern(p: Vector2) -> void:
	_rod(p,p,2.29,10.72,.107,STEEL)
	_rod(p,p,2.45,4.33,.19,SHADOW)
	for j in 3:
		var q := p+Vector2.from_angle(j*TAU/3.+p.y)*.69
		_rod(p,q,9.71,10.96,.075,STEEL)
		var hub := _xyz(q,11.24)
		for k in 5:
			var x := _xyz(Vector2.from_angle(k*TAU/5.),0.)*.365
			var y := _xyz(Vector2.from_angle((k+1)*TAU/5.),0.)*.365
			_face(hub+x,hub+y,hub+Vector3.UP*.41,LIGHT)
			_face(hub+y,hub+x,hub-Vector3.UP*.41,LIGHT)
