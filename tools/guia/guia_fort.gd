extends "res://tools/guia/hill_mesh.gd"
## Guia Fortress. The mapped boundary encloses the lower court as well
## as the fortified terrace. Roof and focal heights share the world datum.
const APRON := 86.90
const COURT := 92.70
const TOWER := Vector2(25.376,-838.774)
const DOOR := Vector2(17.915,-848.365)
const INTO := Vector2(.99049,-.13760)
const RIGHT := Vector2(.13760,.99049)
const LIME := Color("f5efe0")
const SUN := Color("e4af4d")
const EDGE := Color("f6cc72")
const SLATE := Color("827f74",.795)
const GRANITE := Color("a5a397",.795)
const TERRACOTTA := Color("af513b")
const TILE := Color("cb7052")
const SHADOW := Color("3b433f")
const IRONWORK := Color("29363f")
const CUPOLA := Color("b02a30")
const MARBLE_TREAD := Color("d8c8a5")
const REVEAL_GLASS := Color("395250",.95)
const LENS := Color("ffe5ac",.818)


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> bool:
	st=batch
	match id:
		230576209:
			# Way 230576208 is excluded from generic lots. Emit the
			# tower and both courts once with the neighbouring chapel.
			_fortifications()
			_chapel(ring)
			_lighthouse()
		230576210:
			# The 97.8 m roof marker includes the hill. This is not
			# a further 97.8 metres of accommodation over the rampart.
			_quarters(ring,APRON,roof-base,1)
		643625401:
			_guardhouse(ring)
		755265986:
			_quarters(ring,APRON,91.77,2)
		1046208156:
			_quarters(ring,APRON,91.48,1)
		_:
			return false
	return true


func _local(d: float,w: float) -> Vector2:
	return DOOR+INTO*d+RIGHT*w


func _fortifications() -> void:
	# OSM 404669396 and 643625403 have the same nineteen corners.
	var site := PackedVector2Array([Vector2(23.8,-888.),Vector2(28.95,-879.75),
			Vector2(33.12,-880.19),Vector2(33.74,-875.33),Vector2(61.03,-874.92),
			Vector2(67.44,-866.56),Vector2(68.48,-858.15),Vector2(45.4,-845.03),
			Vector2(46.25,-841.39),Vector2(22.94,-831.89),Vector2(22.02,-832.72),
			Vector2(-.57,-821.3),Vector2(-1.67,-827.6),Vector2(.76,-828.33),
			Vector2(0.,-832.45),Vector2(-4.31,-855.57),Vector2(1.62,-855.19),
			Vector2(2.6,-851.06),Vector2(8.69,-850.95)])
	writer._block(st,site,74.,APRON,SLATE)
	for i in site.size():
		var a := site[i]
		var b := site[(i+1)%site.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		# A battered stone curtain above the uneven slope. The lower
		# unadorned foundation continues into the steepest part.
		_quad(_xyz(a+n*.97,APRON-5.9),_xyz(b+n*.97,APRON-5.9),
				_xyz(b+n*.08,APRON),_xyz(a+n*.08,APRON),GRANITE)
		_rib(a,b,APRON-6.17,APRON-5.9,1.04,SLATE)
		if i not in [3,7,8,9,15,16]:
			_parapet(a,b,APRON,.78)
	# Higher gun terrace and the west stair facing the nave. No
	# crenellations. The parapet dips locally where a gun looks out.
	var terrace := PackedVector2Array([_local(-4.65,-4.73),_local(6.9,-23.15),
			_local(19.1,-23.15),_local(19.1,-5.1),_local(24.8,4.3),
			_local(25.4,10.7),_local(2.76,16.27),_local(1.76,15.83),_local(-4.65,17.58)])
	writer._block(st,terrace,APRON-.21,COURT,GRANITE)
	for i in terrace.size():
		var a := terrace[i]
		var b := terrace[(i+1)%terrace.size()]
		if i==8:
			_parapet(a,_local(-4.65,.96),COURT,.75)
			_parapet(_local(-4.65,-2.07),b,COURT,.75)
		elif i in [4,5]:
			var pin := a.lerp(b,.46)
			var u := a.direction_to(b)
			_parapet(a,pin-u*1.61,COURT,.8)
			_parapet(pin-u*1.61,pin+u*1.61,COURT,.28)
			_parapet(pin+u*1.61,b,COURT,.8)
			_gun(pin,u)
		else:
			_parapet(a,b,COURT,.83)
	var start := _local(-13.25,-.55)
	var end := _local(-4.65,-.55)
	for j in 30:
		var p := start.lerp(end,(j+1.)/30.)
		var y := lerpf(APRON,COURT,(j+1.)/30.)
		_rib(p-RIGHT*1.48,p+RIGHT*1.48,APRON-.043,y,.30,Color("cbbb9f"))
	for k: float in [-1.,1.]:
		var shift := RIGHT*k*1.47
		_beam(start+shift,end+shift,APRON-.44,COURT-.44,.31,1.02,LIME)
		_beam(start+shift,end+shift,APRON+.58,COURT+.58,.37,.12,TERRACOTTA)
	# Low corner sentry turret over the outer angle.
	var guard := site[11]+Vector2(.69,-1.25)
	_drum(guard,APRON-.06,APRON+2.13,.90,.87,LIME,12)
	_drum(guard,APRON+2.13,APRON+2.31,.98,.98,SUN,12)
	_drum(guard,APRON+2.31,APRON+3.06,.97,.084,LIME,12)


func _parapet(a: Vector2,b: Vector2,y: float,h: float) -> void:
	var axis := a.direction_to(b)
	var inset := Vector2(-axis.y,axis.x)*.29
	_rib(a+inset,b+inset,y-.13,y+h,.54,SLATE)
	_rib(a+inset,b+inset,y+h,y+h+.11,.59,Color("c5ae94"))


func _gun(p: Vector2,u: Vector2) -> void:
	var n := Vector2(u.y,-u.x)
	var back := p-n*2.43
	for k: float in [-1.,1.]:
		var shift := u*k*.40
		_beam(back+shift,p+shift-n*.36,COURT,COURT+.16,.23,.31,Color("765645"))
	writer._tube(st,_xyz(back,COURT+.52),_xyz(p+n*.52,COURT+1.04),.19,IRONWORK)
	writer._tube(st,_xyz(p+n*.32,COURT+1.005),_xyz(p+n*.57,COURT+1.049),.234,SHADOW)


# Tapered drums and gallery bands share their seams. A vertex normal
# follows the local slope so the white shaft catches a continuous light.
func _drum(c: Vector2,lo: float,hi: float,r: float,s: float,paint: Color,count := 24) -> void:
	var slope := (r-s)/(hi-lo)
	st.set_color(paint)
	st.set_uv(Vector2.ZERO)
	for i in count:
		var a := Vector2.from_angle(TAU*i/count)
		var b := Vector2.from_angle(TAU*(i+1)/count)
		for j: int in [0,1,3,0,3,2]:
			var axis := a if j%2==0 else b
			st.set_normal(_xyz(axis,slope).normalized())
			st.add_vertex(_xyz(c+axis*(r if j<2 else s),lo if j<2 else hi))


func _gallery(g: float,r: float) -> void:
	_drum(TOWER,g-.35,g-.14,r-.32,r+.05,SUN)
	_drum(TOWER,g-.14,g,r+.05,r+.05,LIME)
	_drum(TOWER,g,g+.06,r+.05,r-.52,LIME)
	for y: float in [.10,.51,.92]:
		_drum(TOWER,g+y,g+y+.054,r,r,IRONWORK)
	for i in 18:
		var pin := TOWER+Vector2.from_angle(TAU*i/18.)*r
		_post(pin,g-.12,g+1.02,.046,IRONWORK)


func _lighthouse() -> void:
	var g := COURT
	# Broad stone footing, then a 7 m to 5 m diameter shaft.
	_drum(TOWER,g-.09,g+.24,4.47,4.09,LIME)
	_drum(TOWER,g+.24,g+.95,4.09,3.50,LIME)
	_drum(TOWER,g+.95,g+2.85,3.50,3.17,LIME)
	_drum(TOWER,g+2.85,g+10.36,3.17,2.81,LIME)
	_drum(TOWER,g+10.36,g+10.52,2.81,2.50,IVORY)
	_gallery(g+10.46,3.04)
	_drum(TOWER,g+10.52,g+13.04,2.50,2.50,LIME)
	_gallery(g+13.05,2.71)
	# Shallow landing and yellow door surround, both facing the court.
	var facing := -INTO
	var foot := TOWER+facing*3.43
	_arch(foot,facing,g+.32,g+2.48,.58,.34,.18,SUN)
	_rib(foot+RIGHT*.51,foot-RIGHT*.51,g+.32,g+2.44,.12,JADE)
	for j in 3:
		_rib(foot+RIGHT*.95,foot-RIGHT*.95,g+.01,g+.16+.13*(2-j),1.23-j*.32,MARBLE_TREAD)
	for j in 3:
		var normal := facing.rotated(-.48-j*.58)
		var y: float = g+[6.63,3.34,7.95][j]
		var pos: Vector2 = TOWER+normal*[3.03,3.20,2.96][j]
		_arch(pos,normal,y,y+.66,.19,.109,.087,SUN)
	var exit_n := facing.rotated(-1.16)
	var across := Vector2(-exit_n.y,exit_n.x)
	var landing := TOWER+exit_n*2.43
	_rib(landing-across*.4,landing+across*.4,g+10.52,g+12.63,.13,JADE)
	# Observation gallery, framed lantern and crimson cap. The focal
	# band centre is Y108.0. Lettering tag .818 lights it at night.
	_drum(TOWER,g+12.99,g+13.16,2.77,1.28,IVORY)
	_drum(TOWER,g+13.16,g+14.04,1.29,1.17,LIME,16)
	_drum(TOWER,g+14.04,g+14.18,1.24,1.24,IRONWORK,16)
	_drum(TOWER,g+14.18,g+14.72,1.066,1.066,GLASS,16)
	_drum(TOWER,g+14.72,g+15.88,1.07,1.07,LENS,16)
	_drum(TOWER,g+15.88,g+16.02,1.20,1.20,IVORY,16)
	for i in 8:
		var post := TOWER+Vector2.from_angle(TAU*i/8.)*1.081
		_post(post,g+14.12,g+16.08,.076,WHITE)
	_drum(TOWER,g+16.02,g+16.31,1.17,1.056,CUPOLA,16)
	_drum(TOWER,g+16.31,g+16.62,1.056,.77,CUPOLA,16)
	_drum(TOWER,g+16.62,g+16.87,.77,.19,CUPOLA,16)
	_drum(TOWER,g+16.87,g+17.13,.19,.28,CUPOLA,12)
	_drum(TOWER,g+17.13,g+17.41,.28,.066,CUPOLA,12)
	_post(TOWER,g+17.4,g+18.3,.038,IRONWORK)
	_box(TOWER,.076,.076,g+18.27,g+18.3,IRONWORK)
	_beam(TOWER-RIGHT*.40,TOWER+RIGHT*.40,g+17.76,g+17.76,.044,.058,IRONWORK)



func _triangle(a: Vector3,b: Vector3,c: Vector3,paint: Color) -> void:
	st.set_color(paint)
	st.set_normal((c-a).cross(b-a).normalized())
	st.set_uv(Vector2.ZERO)
	for v: Vector3 in [a,b,c]:
		st.add_vertex(v)


# Closed end walls and tiled slopes, each with its own normal. The
# shallow eave projects beyond the masonry, with a darker ridge tile.
func _pitched(a: Vector2,b: Vector2,depth: float,eave: float,ridge: float,wall: Color) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var c := a.lerp(b,.5)
	var back := -n*depth
	_triangle(_xyz(a,eave),_xyz(b,eave),_xyz(c,ridge),wall)
	_triangle(_xyz(b+back,eave),_xyz(a+back,eave),_xyz(c+back,ridge),wall)
	var peak := _xyz(c+n*.14,ridge)
	var far := _xyz(c+back-n*.14,ridge)
	var p := _xyz(a-u*.23+n*.14,eave-.072)
	var q := _xyz(b+u*.23+n*.14,eave-.072)
	var reach := _xyz(back-n*.28,0.)
	_quad(p,peak,far,p+reach,TILE)
	_quad(peak,q,q+reach,far,TERRACOTTA)
	_beam(c+n*.22,c+back-n*.22,ridge-.024,ridge-.024,.21,.089,TERRACOTTA)
	var steps := maxi(4,roundi(depth/.67))
	for k in steps:
		var offset := back*((k+.5)/steps)
		for edge: Vector2 in [a-u*.19,b+u*.19]:
			_beam(edge+offset,c+offset,eave-.075,ridge-.028,.055,.072,Color("99523d"))


func _pediment(mid: Vector2,n: Vector2,w: float,y: float,tip: float,thick: float) -> void:
	var u := Vector2(-n.y,n.x)
	var a := mid-u*w
	var b := mid+u*w
	_triangle(_xyz(a,y),_xyz(b,y),_xyz(mid,tip),LIME)
	_beam(a-u*.08,b+u*.08,y-thick,y-thick,.40,thick,SUN)
	_beam(a,mid,y,tip,.38,thick,SUN)
	_beam(mid,b,tip,y,.38,thick,SUN)
	_beam(a,mid,y+thick,tip+thick,.44,.076,EDGE)
	_beam(mid,b,tip+thick,y+thick,.44,.076,EDGE)


# Small quatrefoil over the door. Each lobe has a true opening colour
# and an ochre stone surround rather than a circular decal.
func _rose(c: Vector2,y: float) -> void:
	var centre := _xyz(c,y)
	var normal := _xyz(-INTO,0.)
	var axis := _xyz(-RIGHT,0.)
	for i in 24:
		var t := TAU*i/24.
		var f := TAU*(i+1)/24.
		var a := (axis*cos(t)+Vector3.UP*sin(t))*(.417+.085*cos(4.*t))
		var b := (axis*cos(f)+Vector3.UP*sin(f))*(.417+.085*cos(4.*f))
		_triangle(centre,centre+a,centre+b,SHADOW)
		_quad(centre+a,centre+b,centre+b*1.208,centre+a*1.208,SUN)
	for sign_x: float in [-1.,1.]:
		writer._tube(st,centre-axis*.24+normal*.04+Vector3.UP*.24*sign_x,
				centre+axis*.24+normal*.04-Vector3.UP*.24*sign_x,.032,IRONWORK)


func _chapel(ring: PackedVector2Array) -> void:
	# Thick walls and projecting buttresses around the 16 by 4.7 m nave.
	# The entrance is the short west side facing the stair, not the long
	# sacristy wing at right angles to the vaulted nave.
	var g := COURT
	var eave := g+4.8
	var ridge := g+7.22
	var a := _local(0.,3.21)
	var b := _local(0.,-3.21)
	var length := 17.98
	var back := INTO*length
	writer._block(st,PackedVector2Array([a,b,b+back,a+back]),g-.2,eave,LIME)
	_pitched(a,b,length,eave,ridge,LIME)
	for side: float in [-1.,1.]:
		var pin := DOOR+RIGHT*side*2.78
		_rib(pin+RIGHT*.29,pin-RIGHT*.29,g,eave,.18,SUN)
		_rib(pin+RIGHT*.38,pin-RIGHT*.38,g,g+.29,.32,EDGE)
		_rib(pin+RIGHT*.39,pin-RIGHT*.39,eave-.46,eave-.25,.26,EDGE)
		var jamb := DOOR+RIGHT*side*.93
		_rib(jamb+RIGHT*.16,jamb-RIGHT*.16,g,g+2.87,.23,SUN)
		_rib(jamb+RIGHT*.21,jamb-RIGHT*.21,g,g+.22,.31,EDGE)
		var outer := RIGHT*side
		var end_a := a if side>0. else b+back
		var end_b := a+back if side>0. else b
		_rib(end_a,end_b,eave-.36,eave,.24,SUN)
		for k in 5:
			var d := 1.14+k*3.89
			if side<0. and d>8.5:
				continue
			var buttress := _local(d,3.2*side)
			var p := buttress+outer*.43
			_beam(p-INTO*.49,p+INTO*.49,g-.12,g-.12,.89,3.31,LIME)
			_beam(buttress+outer*.91,buttress, g+3.17,g+3.9,1.06,.18,TERRACOTTA)
			if k<4:
				var slot := _local(d+1.87,3.21*side)
				_arch(slot,outer,g+1.57,g+3.11,.346,.31,.082,EDGE)
	_rib(DOOR+RIGHT*.76,DOOR-RIGHT*.76,g,g+2.71,.066,Color("18342d"))
	_rib(DOOR+RIGHT*.031,DOOR-RIGHT*.031,g+.12,g+2.62,.11,JADE)
	_rib(DOOR+RIGHT*1.16,DOOR-RIGHT*1.16,g+.014,g+.11,.57,IVORY)
	_pediment(DOOR-INTO*.18,-INTO,1.29,g+2.95,g+3.46,.155)
	_rose(DOOR-INTO*.051,g+4.06)
	_pediment(DOOR-INTO*.23,-INTO,3.49,eave+.22,ridge,.23)
	_post(DOOR,ridge+.24,ridge+1.31,.046,IRONWORK)
	_beam(DOOR-RIGHT*.27,DOOR+RIGHT*.27,ridge+.979,ridge+.979,.082,.074,IRONWORK)
	# Mapped T-plan sacristy. The narrow end meets the chancel behind it.
	var l := ring[8]
	var r := ring[0]
	var d := -RIGHT
	var rear := -d*17.97
	var stone := Color("c7c3ae",.795)
	var sill := g+3.78
	writer._block(st,PackedVector2Array([l,r,r+rear,l+rear]),g-.09,sill,stone)
	_pitched(l,r,17.97,sill,g+5.93,stone)
	for wall: int in [0,1]:
		var p := l+rear if wall==0 else r
		var q := l if wall==0 else r+rear
		var u := p.direction_to(q)
		for j in 4:
			var pin := p.lerp(q,(j+.5)*.25)
			_rib(pin-u*.63,pin+u*.63,g+.93,g+2.67,.09,IVORY)
			_rib(pin-u*.49,pin+u*.49,g+1.06,g+2.52,.148,SHADOW)


func _quarters(ring: PackedVector2Array,g: float,top: float,front: int) -> void:
	var a := ring[front]
	var b := ring[(front+1)%ring.size()]
	var depth := b.distance_to(ring[(front+2)%ring.size()])
	var eave := top-minf(2.68,a.distance_to(b)*.187)
	var tall := eave-g>6.
	var rows := 2 if tall else 1
	var stone := Color("c5beaa",.795) if tall else LIME
	writer._block(st,ring,g-.14,eave,stone)
	_pitched(a,b,depth,eave,top-.065,stone)
	for i in ring.size():
		var p := ring[i]
		var q := ring[(i+1)%ring.size()]
		var u := p.direction_to(q)
		var count := maxi(2,roundi(p.distance_to(q)/3.31))
		_rib(p,q,g,g+.48,.085,GRANITE if tall else SUN)
		_rib(p,q,eave-.26,eave,.27,LIME)
		for j in count:
			var at := p.lerp(q,(j+.5)/count)
			for k in rows:
				var door := j==0 and i==front and k==0
				var y := g+(eave-g)*k/rows
				var lo := y+.026 if door else y+1.08
				_rib(at-u*.61,at+u*.61,lo,y+2.61,.077,SUN if door else LIME)
				_rib(at-u*.506,at+u*.506,lo+.035,y+2.5,.112,JADE if door else REVEAL_GLASS)



func _guardhouse(ring: PackedVector2Array) -> void:
	var eave := APRON+3.78
	writer._block(st,ring,APRON-.09,eave,LIME)
	_pitched(ring[3],ring[4],13.66,eave,COURT-.21,LIME)
	for i: int in [0,2,4,6,7]:
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var count := maxi(1,roundi(a.distance_to(b)/3.38))
		_rib(a,b,APRON,APRON+.52,.082,SUN)
		_rib(a,b,eave-.11,eave+.046,.24,TERRACOTTA)
		for j in count:
			var door := i==2 or (j==0 and i==0)
			var p := a.lerp(b,(j+.5)/count)
			var y := APRON+(.061 if door else 1.28)
			_rib(p-u*.61,p+u*.61,y,APRON+2.86,.071,GRANITE)
			_rib(p-u*.52,p+u*.52,y+.023,APRON+2.73,.131,JADE if door else GLASS)
