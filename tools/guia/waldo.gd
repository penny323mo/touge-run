extends "res://tools/guia/hill_mesh.gd"
## Waldo, 1071 Av. da Amizade. Heights include the street podium. The
## side lane is only 2.8 m from the corner, so recess the entrance into
## the parcel instead of growing a second facade into the junction.
const WALDO_PODIUM := 25.4
const PLINTH := Color("625453",.632)
const BASALT := Color("473e3f",.632)
const VEIN := Color("8d7970",.632)
const PAVING := Color("ae9d89",.692)
const CEILING := Color("89553c",.692)
const GUNMETAL := Color("494849",.652)
const PANEL := Color("797774",.652)
const CHROME := Color("bbc3c3",.652)
const COPPER := Color("9d5625",.652)
const BRASS := Color("c29a64",.652)
const PEARL := Color("cac4bc")
const INK := Color("222228")
const REFLECTION := Color("354c62",.95)
const INSIDE := Color("413333",.672)
const LANTERN := Color("ffd897",.818)
const HONEY := Color("ffcd42",.818)


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> bool:
	var y: float=writer.road[478][1]
	st=batch
	match id:
		205784420:
			_hotel_entry(ring,y,y+roof-base)
		1201888818:
			_hotel_tower(ring,y+WALDO_PODIUM,y+roof-base)
		_:
			return false
	return true


func _face(a: Vector2,b: Vector2,lo: float,hi: float,d: float,paint: Color) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)*d
	_quad(_xyz(a+n,lo),_xyz(b+n,lo),_xyz(b+n,hi),_xyz(a+n,hi),paint)


func _hotel_tower(ring: PackedVector2Array,lo: float,hi: float) -> void:
	# Two inward steps at the glass corner, eleven occupied bands. The
	# silhouette includes the open metal roof screen and rear lift core.
	var p := ring[2]
	var f := ring[1].direction_to(p)
	var u := p.direction_to(ring[3])
	var wall := PackedVector2Array([ring[0],ring[1],p-f*5.42,p-f*5.42+u*1.93,
			p-f*1.88+u*1.93,p-f*1.88+u*5.32,p+u*5.32,ring[3]])
	var roof := hi-2.28
	writer._block(st,wall,lo-.08,roof,INK)
	for i in wall.size():
		var a := wall[i]
		var b := wall[(i+1)%wall.size()]
		var v := a.direction_to(b)
		var n := Vector2(v.y,-v.x)
		var cols := maxi(1,roundi(a.distance_to(b)/1.92))
		var inset := i in [2,3,4,5]
		var glass := Color("203851",.95) if inset else Color("425d70",.95)
		var step := (roof-lo-.62)/11.
		for j in 11:
			var y := lo+step*j
			var line := y+step*(.29 if inset else .362)
			var shade := GUNMETAL if inset else Color("707981",.652)
			_face(a,b,y,line,.15,shade)
			_rib(a,b,line,line+.071,.19,CHROME)
			_face(a,b,line+.071,y+step,.074,glass)
			_rib(a,b,y+step-.066,y+step,.152,INK)
		for j in cols+1:
			var pin := a.lerp(b,float(j)/cols)
			_rib(pin-v*.022,pin+v*.022,lo,roof-.54,.107,GUNMETAL)
		if i==6:
			var seam := a.lerp(b,.55)
			_rib(seam-v*.11,seam+v*.11,lo,roof,.224,GUNMETAL)
			_rib(seam-v*.052,seam+v*.052,lo+.47,roof,.29,CHROME)
		if i==0:
			var mid := a.lerp(b,.53)
			_rib(mid-v*4.72,mid+v*4.72,lo,hi,.23,GUNMETAL)
			for j in 10:
				var y := lo+.86+j*step
				_rib(mid-v*1.79,mid+v*1.79,y,y+1.65,.26,REFLECTION)
				for side: float in [-1.,1.]:
					var pin := mid+v*3.65*side
					_rib(pin-v*.26,pin+v*.26,y+.31,y+1.14,.26,INSIDE)
		_rib(a,b,roof-.64,roof,.25,GUNMETAL)
		if i==1 or i==6:
			var h := a-n*.66
			var k := b-n*.66
			_beam(h,k,hi-.071,hi-.071,.075,.071,GUNMETAL)
			for j in 4:
				var y := roof+.4+j*.42
				_beam(h,k,y,y,.043,.037,GUNMETAL)
			for j in 11:
				var at := h.lerp(k,j/10.)
				_post(at,roof,hi,.065,GUNMETAL)
				if j<10:
					var next := h.lerp(k,(j+1)/10.)
					writer._tube(st,_xyz(at,roof if j%2==0 else hi-.06),_xyz(next,hi-.06 if j%2==0 else roof),.044,GUNMETAL)


func _hotel_entry(ring: PackedVector2Array,g: float,top: float) -> void:
	var c := ring[1]
	var u := c.direction_to(ring[2])
	var n := Vector2(u.y,-u.x)
	var towards := ring[0].direction_to(c)
	var width := c.distance_to(ring[2])
	var y := g+.37
	var cap := g+6.51
	# Preserve the mapped outline above the sheltered portico. Set back
	# the ground floor, leaving the central passage clear to the lobby.
	var inside := PackedVector2Array([ring[0]+u*1.82,c+u*1.82-n*7.65,
			ring[2]-u*1.82-n*7.65,ring[3]-u*1.82])
	writer._block(st,inside,g-2.,cap,BASALT)
	writer._block(st,ring,cap,top,GUNMETAL)
	_forecourt(c,u,n,width,g)
	_entrance(c,u,n,width,y,cap)
	for i in [0,2]:
		_return(ring[i],ring[(i+1)%4],i==0,y,cap,top)
	var right := ring[2]
	var side := c-towards*12.6
	_rib(c,right,cap-.31,cap+.51,.35,GUNMETAL)
	_rib(side,c,cap-.31,cap+.51,.35,GUNMETAL)
	_rib(c,right,top-1.14,top,.27,GUNMETAL)
	_rib(side,c,top-1.14,top,.27,GUNMETAL)
	# Light raised tiles wrap the narrow approach face, then turn the
	# corner and step across the head of the grey hotel sign.
	var edge := c+u*5.78
	_pearls(side,c,cap+.52,top-1.15,13,18)
	_pearls(c,edge,cap+.52,top-1.15,6,18)
	_pearls(edge,edge+u*7.68,top-4.01,top-1.15,8,3)
	_sign_panel(edge,right-u*.14,cap+.57,top-4.01)
	var out := Vector2(towards.y,-towards.x)
	for j in 4:
		var pin := c-towards*(4.93 if j<2 else 8.35)
		var h := top-4.86-4.08*j if j<2 else top-8.97-2.86*(j-2)
		var size := 3.20 if j<2 else 2.12
		_bracket(pin,out,h,size*.76)
		_raised_letters(pin+out*.68,out,h,size,size*1.16,.235,"華都酒店"[j],HONEY,650,COPPER)


# Smooth shallow convex stamp. The panel is a real light catcher at
# grazing angles, including along the outer edge seen by the driver.
func _pearls(a: Vector2,b: Vector2,lo: float,hi: float,cols: int,rows: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var axis := _xyz(n,0.)
	var step := (hi-lo)/rows
	var width := a.distance_to(b)/cols
	_rib(a,b,lo,hi,.161,PEARL)
	for col in cols+1:
		var line := a+u*(col*width)
		_face(line-u*.013,line+u*.013,lo,hi,.173,GUNMETAL)
	for row in rows:
		var y := lo+step*row
		_face(a,b,y,y+.025,.172,GUNMETAL)
		for col in cols:
			var centre := _xyz(a+u*((col+.5)*width)+n*.166,y+.5*step)
			var r := minf(step,width)*.437
			st.set_color(PEARL)
			st.set_uv(Vector2.ZERO)
			for j in 8:
				st.set_normal(axis)
				st.add_vertex(centre+axis*.164)
				for k in [j,j+1]:
					var dir := _xyz(u*cos(k*PI*.25),sin(k*PI*.25))
					st.set_normal((dir*.78+axis*.63).normalized())
					st.add_vertex(centre+dir*r)


func _sign_panel(a: Vector2,b: Vector2,lo: float,hi: float) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var mid := (a+b)*.5
	_rib(a,b,lo,hi,.20,INK)
	_rib(a+u*.13,b-u*.13,lo+.13,hi-.13,.248,PANEL)
	for i in range(1,12):
		var p := a.lerp(b,float(i)/12.)
		_face(p-u*.009,p+u*.009,lo+.13,hi-.13,.25,GUNMETAL)
	for i in 10:
		var h := lerpf(lo+.18,hi-.18,i/9.)
		_rib(a+u*.12,b-u*.12,h,h+.091,.328,GUNMETAL)
		_rib(a+u*.12,b-u*.12,h+.061,h+.112,.352,CHROME)
	# Mountings stand off the louvres. Gold faces, solid ochre returns.
	for i in 6:
		_bracket(mid+u*((i-2.5)*2.49),n,hi-3.79,2.28)
		if i<3:
			_bracket(mid+u*(.46+i*2.62),n,lo+6.01,2.38)
			_bracket(mid+u*(.56-i*1.75),n,lo+3.67,1.62)
	_raised_letters(mid+n*.66,n,hi-3.79,14.79,3.20,.235,"華 都 酒 店",HONEY,650,COPPER)
	_raised_letters(mid+u*3.08+n*.66,n,lo+6.01,7.84,1.98,.235,"Waldo",HONEY,750,COPPER)
	_raised_letters(mid-u*1.19+n*.66,n,lo+3.67,5.30,1.64,.235,"Hotel",HONEY,750,COPPER)


func _bracket(p: Vector2,n: Vector2,y: float,w: float) -> void:
	var u := Vector2(-n.y,n.x)
	for side: float in [-1.,1.]:
		var m := p+u*side*w*.32
		_beam(m+n*.14,m+n*.46,y-.23,y-.23,.061,.48,GUNMETAL)
	_beam(p-u*w*.5+n*.418,p+u*w*.5+n*.418,y-.036,y-.036,.067,.072,GUNMETAL)


func _forecourt(c: Vector2,u: Vector2,n: Vector2,w: float,g: float) -> void:
	# Public pavement and the three low risers photographed at the
	# hotel. Keep the side lane (way 507867771) open to the kerb.
	var a := c-u*.69
	var b := c+u*(w+.68)
	_beam(a-n*3.13,b-n*3.13,g-1.86,g-1.86,9.94,2.23,PLINTH)
	for j in 3:
		var offset := n*(1.93+.36*j)
		_beam(a+offset,b+offset,g-1.4,g-1.4,.38,1.72-.106*j,VEIN)
		_beam(a+offset+n*.156,b+offset+n*.156,g+.283-.106*j,g+.283-.106*j,.038,.036,CHROME)
	_beam(a+n*5.59,b+n*5.59,g-1.86,g-1.86,5.25,1.94,PAVING)
	_beam(a+n*8.22,b+n*8.22,g-1.9,g-1.9,.29,1.995,VEIN)
	for j in 9:
		var pos := a.lerp(b,j/8.)
		_beam(pos+n*2.94,pos+n*8.08,g+.081,g+.081,.088,.009,BAND_STONE)
	for j in 6:
		var p := a.lerp(b,(j+.54)/6.)
		_beam(p-u*2.11+n*7.69,p+u*2.11+n*7.69,g+.089,g+.089,.14,.019,GRATE)
	for i: int in [0,1,4,5]:
		var p := c+u*(.71+(w-1.42)*i/5.)+n*6.88
		_post(p,g+.08,g+.94,.124,JADE)
		_post(p,g+.79,g+.88,.132,CHROME)
		_post(p,g+.9,g+.975,.12,JADE)
	var start := c-u*2.965-n*45.115
	var end := c-u*2.804+n*7.657
	_beam(start,end,g-2.14,g-1.58,3.92,1.56,Color("484747"))
	for side: float in [-1.,1.]:
		var off := u*side
		_beam(start+off*2.09,end+off*2.09,g-1.57,g-1.01,.32,1.15,VEIN)
		_beam(start+off*1.73,end+off*1.73,g-.566,g-.006,.11,.022,Color("ce9a37"))
	# Short transverse markings return across the side lane only.
	for j in 6:
		var p := end-n*.2-u*(1.61-j*.63)
		_beam(p-n*2.36,p,g-.034,g+.004,.35,.018,IVORY)


const GRATE := Color("353b3b")
const BAND_STONE := Color("796f64",.692)


func _entrance(c: Vector2,u: Vector2,n: Vector2,w: float,y: float,cap: float) -> void:
	var step := (w-1.42)/5.
	var start := c+u*.71
	var back := n*3.25
	# A continuous warm soffit above the open walk, with inset lights.
	_beam(c-n*3.71,c+u*w-n*3.71,cap-.27,cap-.27,7.62,.31,CEILING)
	for j in 6:
		var p := start+u*(j*step)
		_pier(p-n*.58,u,n,y,cap)
		if j==5:
			continue
		var centre := p+u*step*.5
		for k in 3:
			var spot := centre-n*(.91+1.49*k)
			_beam(spot-u*.18,spot+u*.18,cap-.324,cap-.324,.34,.063,GUNMETAL)
			_beam(spot-u*.123,spot+u*.123,cap-.34,cap-.34,.196,.029,LANTERN)
		var a := p-back
		var b := a+u*step
		if j==2:
			_lobby(a,b,u,n,y,cap)
		else:
			# The metal diamonds over the curtained glazing are folded
			# into alternating facets, with a dark backing between them.
			_rib(a,b,y,y+3.45,.11,INSIDE)
			_rib(a,b,y+3.45,cap-.28,.13,INK)
			_rib(a,b,y+3.38,y+3.52,.29,BRASS)
			_rib(a,b,y+.01,y+.21,.23,GUNMETAL)
			for k in 7:
				for row in 2:
					var p0 := a+u*(k+.5)*(step/7.)+n*.169
					var h := y+4.04+row*.95
					_facet(p0,u,n,h,step/14.6,.46,k+row)
			for k in 4:
				var mullion := a+u*(step*k/3.)
				_rib(mullion-u*.044,mullion+u*.044,y+.2,y+3.48,.192,BRASS)
		var p1 := a+n*.04
		_rib(p1-u*.16,p1+u*.16,y,cap-.27,.24,BASALT)
	# Return walls close the wind lobbies at each end without filling the
	# gap under the front beam or pushing any wall across the side lane.
	for side: float in [-1.,1.]:
		var p := c+u*(1.82 if side<0. else w-1.82)
		_beam(p-n*3.25,p-n*7.64,y,y,.21,cap-y-.29,VEIN)
		_beam(p-n*3.25,p-n*7.64,y+.81,y+.81,.29,.08,BRASS)


func _pier(p: Vector2,u: Vector2,n: Vector2,y: float,cap: float) -> void:
	_beam(p-u*.487,p+u*.487,y-.13,y-.13,1.06,cap-y-.14,BASALT)
	_beam(p-u*.55,p+u*.55,y-.15,y-.15,1.18,.97,PLINTH)
	_beam(p-u*.556,p+u*.556,y+.81,y+.81,1.19,.044,CHROME)
	_beam(p-u*.53,p+u*.53,cap-.84,cap-.84,1.14,.12,VEIN)
	_beam(p-u*.59,p+u*.59,cap-.72,cap-.72,1.23,.44,PLINTH)
	for k in 4:
		var h := y+1.3+k*1.07
		_beam(p-u*.494,p+u*.494,h,h,1.07,.022,INK)
	# Projecting brass escutcheon and frosted wall sconce.
	var s := p+n*.547
	_beam(s-u*.185,s+u*.185,y+2.13,y+2.13,.06,.72,BRASS)
	_beam(s+n*.09-u*.118,s+n*.09+u*.118,y+2.31,y+2.31,.17,.39,LANTERN)
	_beam(s+n*.09-u*.13,s+n*.09+u*.13,y+2.7,y+2.7,.19,.041,BRASS)


func _facet(p: Vector2,u: Vector2,n: Vector2,h: float,w: float,r: float,i: int) -> void:
	var v := [_xyz(p-u*w,h),_xyz(p,h+r),_xyz(p+u*w,h),_xyz(p,h-r)]
	var mid := _xyz(p+n*(.116 if i%2 else .19),h)
	for k in 4:
		var a: Vector3=v[k]
		var b: Vector3=v[(k+1)%4]
		st.set_normal((b-a).cross(mid-a).normalized())
		st.set_color([BRASS,GUNMETAL,CHROME,COPPER][(i+k)%4])
		for pt: Vector3 in [a,mid,b]:
			st.add_vertex(pt)


func _lobby(a: Vector2,b: Vector2,u: Vector2,n: Vector2,y: float,cap: float) -> void:
	var centre := (a+b)*.5
	var lounge := centre-n*4.33
	# Open sliding leaves show a second room, rather than a painted door.
	_beam(lounge-u*4.23,lounge+u*4.23,y,y,.21,cap-y-.28,VEIN)
	_rib(lounge-u*2.15,lounge+u*2.15,y+.77,y+3.94,.17,INSIDE)
	for i in 10:
		var pin := lounge+u*((i-4.5)*.43)
		_rib(pin-u*.034,pin+u*.034,y+.84,y+3.72,.23,BRASS)
	var desk := lounge+n*1.64
	_beam(desk-u*1.66,desk+u*1.66,y,y,.78,1.02,PLINTH)
	_beam(desk-u*1.73,desk+u*1.73,y+1.01,y+1.01,.86,.085,LANTERN)
	_rib(a,b,y+3.61,cap-.31,.18,INSIDE)
	_rib(a,b,y+3.4,y+3.63,.39,BRASS)
	_raised_letters(centre+n*.33,n,y+4.31,2.24,.52,.14,"waldo",Color("efa17d",.818),500,BRASS)
	for side: float in [-1.,1.]:
		var edge := centre+u*(1.18*side)
		var outer := centre+u*(2.36*side)
		_beam(edge,outer,y+.06,y+.06,.11,3.36,REFLECTION)
		_beam(edge,outer,y+1.16,y+1.16,.13,.086,BRASS)
		_beam(edge,edge+u*(.082*side),y,y,.19,3.49,BRASS)
		_post(edge+u*(.132*side)+n*.17,y+.93,y+2.17,.034,BRASS)
		_beam(outer,outer-n*4.24,y,y,.27,cap-y-.29,PLINTH)
		_beam(outer,outer-n*4.24,cap-.42,cap-.42,.39,.14,LANTERN)
	_beam(centre-u*1.24,centre+u*1.24,y+.014,y+.014,2.16,.018,Color("51322f"))


func _return(a: Vector2,b: Vector2,approach: bool,y: float,cap: float,top: float) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var left := a if approach else a+u*12.69
	var right := b-u*12.69 if approach else b
	# Three distinct bands on the side elevation, with tilted piers
	# under the lower glazing and open diamonds on the upper strip.
	_rib(left,right,cap-.32,cap+.51,.35,GUNMETAL)
	_rib(left,right,top-1.15,top,.25,GUNMETAL)
	var length := left.distance_to(right)
	for window: Vector2 in [Vector2(.57,7.18),Vector2(8.41,10.12),Vector2(11.53,16.28)]:
		_face(left,right,cap+window.x,cap+window.y,.09,REFLECTION)
	for j in 23:
		var p := left.lerp(right,j/22.)
		_rib(p-u*.033,p+u*.033,cap+.49,cap+16.33,.121,GUNMETAL)
	for j in 7:
		var p := left.lerp(right,(j+.5)/7.)
		var high := cap+13.93
		var l := _xyz(p-u*1.11+n*.34,high)
		var r := _xyz(p+u*1.11+n*.34,high)
		for h: float in [-1.55,1.55]:
			var pin := _xyz(p+n*.34,high+h)
			writer._tube(st,pin,l,.084,CHROME)
			writer._tube(st,pin,r,.084,CHROME)
		var base := p+n*.46
		_beam(base-u*.24,base+u*.24,cap+.21,cap+.21,.49,6.98,PANEL)
		var start := p-u*(length/14.)
		var end := p+u*(length/14.)
		_face(start-n*1.64,end-n*1.64,y,cap-.26,.03,INSIDE)
		_beam(p-u*.41-n*.51,p+u*.41-n*.51,y-.13,y-.13,.8,cap-y-.14,PLINTH)
	var join := right if approach else left
	var sign_x := 1. if approach else -1.
	# End bay returns to the entrance at the corner.
	_beam(join,join+u*sign_x*12.65,cap-.3,cap-.3,.63,.31,INK)
	var outer := join+u*sign_x*.14
	var inner := join+u*sign_x*9.34
	_beam(outer-n*1.66,inner-n*1.66,y,y,.2,cap-y-.31,VEIN)
	for j in 2:
		var p := join+u*(sign_x*(2.63+5.2*j))-n*.62
		_pier(p,u,n,y,cap)
