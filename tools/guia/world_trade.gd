extends "res://tools/guia/hill_mesh.gd"
## Manuel Vicente's World Trade Center Macau. The 19-storey red tower
## occupies the west end of way 330914496, next to Edifício Amizade.
## The other end against Grand Lapa contains the low parking ramp.
## The simplified outline omits the intermediate vertices at X57.55
## and X57.62. Restore the division on the original street bearings.
## Facade references: HPIP 503 and Macao News, architecture, Feb 2021.

const OXIDE := Color("9e3541",.632)
const GARNET := Color("812e35",.632)
const SEAL := Color("382833")
const MULLION := Color("33353b",.652)
const STEEL := Color("a6aab0",.652)
const SPANDREL := Color("751f2d",.652)
const LIGHT_STONE := Color("e1ded3",.632)
const PAVING := Color("b7ad9a",.692)
const BACKLIT := Color("312b27",.672)
const FOYER := Color("493934",.672)
const MIRROR := Color("415d6c",.95)


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> bool:
	if id!=330914496:
		return false
	st=batch
	var west := ring[4]
	var east := west.lerp(ring[5],.6022)
	var u := west.direction_to(east)
	var n := Vector2(u.y,-u.x)
	var centre := west.lerp(east,.5)
	var rear := Vector2(57.62,-255.54)
	var depth := -n.dot(rear-east)
	# Expose the ground-floor recess. A continuous solid box across
	# the forecourt would hide the return walls, columns and escalators.
	var tower := PackedVector2Array([west,east,rear,ring[3]])
	var ground := PackedVector2Array([west-n*4.49,east-n*4.49,rear,ring[3]])
	writer._block(st,ground,base-4.82,base+4.28,GARNET)
	writer._block(st,tower,base+4.27,roof,SEAL)
	var floors := PackedFloat32Array([base,base+4.27,base+7.49,base+10.71,base+13.93,base+17.15])
	# Floor 5's conference hall has a taller ceiling. Keep G plus 18
	# occupied levels and a parapet at the surveyed Y67.38 datum.
	for i in 14:
		floors.append(lerpf(base+22.63,roof-1.11,i/13.))
	_offices(centre,u,n,floors,roof)
	_return_wall(ring[3],west,base,roof,floors,5,1)
	_return_wall(rear,ring[3],base,roof,floors,10,2)
	_return_wall(east,rear,base,roof,floors,5,0)
	_gallery_curve(east,n,u,depth,floors,roof)
	_hall(centre,u,n,base)
	_crown(centre,u,n,roof)
	_annex(ring,east,rear,u,n,base)
	_square(west,east,u,n,base)
	return true


func _sheet(a: Vector2,b: Vector2,y: float,h: float,finish: Color) -> void:
	_quad(_xyz(a,y),_xyz(b,y),_xyz(b,h),_xyz(a,h),finish)


func _shaft(p: Vector2,r: float,lo: float,hi: float,finish: Color,count: int = 12) -> void:
	for i in count:
		var a := p+Vector2.from_angle(i*TAU/count)*r
		var b := p+Vector2.from_angle((i+1)*TAU/count)*r
		_sheet(a,b,lo,hi,finish)


# The road face is asymmetric: a split glazed lift spine sits between
# a tall silver curtain wall and three bays of recessed office windows.
func _offices(c: Vector2,u: Vector2,n: Vector2,floors: PackedFloat32Array,roof: float) -> void:
	var lo := floors[0]
	for side: float in [-1.,1.]:
		var pier := c+u*(side*17.53)-n*4.47
		_rib(pier-u*1.61,pier+u*1.61,lo-.32,roof,5.12,OXIDE)
		_rib(pier-u*1.67,pier+u*1.67,lo-.21,lo+.44,5.21,SEAL)
		for k in 2:
			var joint := pier+n*5.144+u*(k-.5)*1.06
			_sheet(joint-u*.018,joint+u*.018,lo+.45,roof,SPANDREL)
		for k in range(1,19):
			var y := floors[k]
			_sheet(pier+n*5.15-u*1.61,pier+n*5.15+u*1.61,y,y+.043,SPANDREL)
		var start := 14 if side>0. else 4
		var a := c+u*(-16. if side<0. else 1.9)
		var b := a+u*14.1
		writer._rooms(st,a+n*.14,b+n*.14,floors[start],roof-1.05,3,19-start,Color("282a34"))
		for bay in 4:
			var jamb := a.lerp(b,bay/3.)
			_rib(jamb-u*.346,jamb+u*.346,floors[start],roof-.83,.681,OXIDE)
			_rib(jamb-u*.43,jamb-u*.341,floors[start],roof-.86,.35,SEAL)
		for level in range(start,19):
			var y := floors[level]
			var h := floors[level+1]
			_rib(a,b,y,y+.81,.73,OXIDE)
			_rib(a,b,y+.78,y+.925,.66,SPANDREL)
			_rib(a,b,h-.22,h,.69,OXIDE)
			for bay in 3:
				var p := a.lerp(b,(bay+.5)/3.)+n*.19
				_sheet(p-u*.042,p+u*.042,y+.91,h-.18,MULLION)
				_sheet(p-u*1.98,p+u*1.98,h-.61,h-.48,MULLION)
				if (level*7+bay*2)%9<3:
					_sheet(p-u*1.96+n*.03,p+u*1.96+n*.03,h-1.06,h-.61,Color("685e56",.652))
		# Full-height cylindrical columns stand clear of the glass.
		# The western row stops at the low transfer beam.
		var head := floors[start]
		_rib(a,b,lo+4.26,head,.23,MIRROR if side>0. else Color("293341",.95))
		for j in 4:
			var p := a.lerp(b,j/3.)+n*.91
			_shaft(p,.355,lo+.16,head+.27,LIGHT_STONE)
			_shaft(p,.39,lo+.05,lo+.46,STEEL)
			if j<3:
				for k in 2:
					var x := a.lerp(b,(j+(k+1)/3.)/3.)
					_rib(x-u*.035,x+u*.035,lo+4.29,head,.31,STEEL if side>0. else MULLION)
		var cuts := 24 if side>0. else 8
		for i in cuts:
			var y := lerpf(lo+4.36,head-.04,i/float(cuts))
			_rib(a,b,y,y+.06,.34,STEEL if side>0. else MULLION)
			if side>0.:
				for j in 4:
					var band := a.lerp(b,j/3.)+n*.91
					_shaft(band,.362,y,y+.023,STEEL,12)
				for j in 9:
					if j%3:
						var hold := a.lerp(b,j/9.)+n*.36
						_sheet(hold-u*.087,hold+u*.087,y-.052,y+.116,LIGHT_STONE)
		_rib(a,b,head-.32,head+.09,.79,GARNET)
	# The central blue-black glazed shaft extends beneath the large T.
	_rib(c-u*1.85,c+u*1.85,lo+4.19,roof-.24,.62,Color("19222a",.95))
	for k in 3:
		var x := c+u*(k-1)*1.73
		_rib(x-u*.064,x+u*.064,lo+4.16,roof-.24,.73,MULLION)
	for i in range(1,19):
		var y := floors[i]
		_rib(c-u*1.8,c+u*1.8,y,y+.091,.68,MULLION)
	_rib(c-u*19.15,c+u*19.15,roof-1.13,roof,.76,GARNET)


# Apply the same measured floor datums to the two returns and the rear.
# A stair core and two service slots break the long southern elevation.
func _return_wall(a: Vector2,b: Vector2,base: float,roof: float,levels: PackedFloat32Array,bays: int,side: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var bottom := 6 if side==0 else 1
	var start := levels[bottom]
	var length := a.distance_to(b)
	writer._rooms(st,a+n*.079,b+n*.079,start,roof-1.1,bays,19-bottom,Color("37404a"))
	for i in bays+1:
		var p := a.lerp(b,float(i)/bays)
		var core := (side==2 and i in [2,8]) or (side==1 and i==2)
		var width := 1.73 if core else (.86 if i==0 or i==bays else .385)
		var left := p if i==0 else p-u*width
		var right := p if i==bays else p+u*width
		_rib(left,right,start,roof,.49 if core else .37,GARNET if core else OXIDE)
		if core:
			for k in range(bottom,19):
				var y := levels[k]+.89
				_rib(p-u*.28,p+u*.28,y,y+1.61,.55,Color("31434d",.95))
		if i<bays and side!=0:
			var slot := p+u*length/bays*.5
			_rib(slot-u*.051,slot+u*.051,start,roof-.94,.18,MULLION)
	for k in range(bottom,19):
		var y := levels[k]
		var h := levels[k+1]
		_rib(a,b,y,y+.88,.43,OXIDE)
		_rib(a,b,y+.84,y+.984,.49,SPANDREL)
		_sheet(a+n*.14,b+n*.14,h-.26,h-.12,MULLION)
	_rib(a,b,roof-1.14,roof,.59,GARNET)
	var low := a+u*4.5 if side==0 else a
	var high := b-u*4.5 if side==1 else b
	_rib(low,high,base+.11,start,.16,GARNET if side==0 else BACKLIT)
	for i in bays:
		var q := low.lerp(high,i/float(bays))
		_rib(q,q+u*.29,base-.09,start,.56,OXIDE)
	_rib(low,high,base+3.99,base+4.36,1.03,LIGHT_STONE)


# HPIP 503 shows the curved stair gallery on the eastern return, above
# the lower link. Its white bands do not cross the principal facade.
func _gallery_curve(east: Vector2,n: Vector2,u: Vector2,depth: float,floors: PackedFloat32Array,roof: float) -> void:
	var c := east-n*(depth*.5)
	var low := floors[6]-.19
	var high := roof-2.43
	var last := c+n*7.15+u*.46
	for i in 13:
		var t := (i+1.)/13.
		var p := c+n*(7.15-14.3*t)+u*(.46+sin(t*PI)*2.26)
		var axis := last.direction_to(p)
		_rib(last,p,low,high,.16,OXIDE if i>8 else Color("26343f",.95))
		if i==0 or i==1 or i==8:
			_rib(last,p,low,high,.27,LIGHT_STONE)
		for j in range(6,19):
			var y := floors[j]
			if y+.42>high:
				break
			_rib(last-axis*.057,p+axis*.057,y,y+.36,.73,LIGHT_STONE)
			_sheet(last+u*.18,p+u*.18,y+.42,y+.58,SPANDREL)
		_rib(last,p,high-.53,high,.67,STEEL)
		_rib(last,p,high,roof-.2,.24,MULLION)
		last=p
	var end := east-n*(depth-1.86)
	_rib(end+n*1.93,end-n*1.83,floors[13],roof-2.34,2.12,GARNET)
	_rib(end+n*1.89,end-n*1.82,floors[13]-.29,floors[13]+.08,2.16,LIGHT_STONE)


# The name is a structural cap of glass blocks. Define the openings in
# metres from the left coping. The stem of the T descends into the lift
# bay. Individual glazed tiles share one recessed, dark metal backing.
func _crown(c: Vector2,u: Vector2,n: Vector2,roof: float) -> void:
	var outlines := [
		[Vector2(0.,0.),Vector2(3.19,0.),Vector2(3.99,3.74),Vector2(4.99,0.),Vector2(7.56,0.),Vector2(8.57,3.74),Vector2(9.35,0.),Vector2(12.63,0.),Vector2(10.57,8.44),Vector2(7.01,8.44),Vector2(6.23,5.38),Vector2(5.43,8.44),Vector2(1.98,8.44)],
		[Vector2(12.98,0.),Vector2(21.86,0.),Vector2(21.86,2.85),Vector2(18.91,2.85),Vector2(18.91,15.23),Vector2(15.93,15.23),Vector2(15.93,2.85),Vector2(12.98,2.85)],
		[Vector2(22.26,0.),Vector2(34.83,0.),Vector2(34.83,3.11),Vector2(31.63,3.11),Vector2(31.63,2.62),Vector2(26.13,2.62),Vector2(26.13,5.92),Vector2(31.63,5.92),Vector2(31.63,5.43),Vector2(34.83,5.43),Vector2(34.83,8.44),Vector2(24.17,8.44)]]
	var origin := _xyz(c+u*17.42+n*1.56,roof)
	var face := _xyz(n,0.)
	var right := _xyz(-u,0.)
	var down := Vector3.DOWN
	var cell := .502
	var shift := face*.075
	for loop: Array in outlines:
		var polygon := PackedVector2Array(loop)
		var indices := Geometry2D.triangulate_polygon(polygon)
		st.set_normal(face)
		st.set_color(MULLION)
		st.set_uv(Vector2.ZERO)
		for k in indices:
			var q := polygon[k]
			st.add_vertex(origin+right*q.x+down*q.y)
		for k in polygon.size():
			var a := polygon[k]
			var b := polygon[(k+1)%polygon.size()]
			var p := origin+right*a.x+down*a.y
			var q := origin+right*b.x+down*b.y
			_quad(p,q,q-face*1.12,p-face*1.12,STEEL)
		for j in 30:
			for i in 69:
				var v := Vector2(i+.5,j+.5)*cell
				if not Geometry2D.is_point_in_polygon(v,polygon):
					continue
				var p := origin+right*v.x+down*v.y+shift
				var a := right*.22
				var b := down*.221
				var glow := Color("a3b6c3",.652) if (i+j)%4 else Color("dae0d9",.652)
				_quad(p-a-b,p+a-b,p+a+b,p-a+b,glow)


func _hall(c: Vector2,u: Vector2,n: Vector2,base: float) -> void:
	var rear := c-n*4.34
	var floor_y := base+.42
	var head := base+4.24
	_rib(rear-u*16.,rear+u*16.,base-.13,head,.08,BACKLIT)
	_beam(c-u*15.94-n*1.74,c+u*15.94-n*1.74,head-.16,head-.16,5.66,.31,PAVING)
	for j in 23:
		var p := rear+u*(j-11.)*1.39
		_rib(p-u*.041,p+u*.041,floor_y,head,.17,STEEL)
		if j%2==0:
			var lamp := p+n*3.25
			_beam(lamp-u*.28,lamp+u*.28,head-.21,head-.21,.26,.059,LIGHT)
	for side: float in [-1.,1.]:
		var gate := c+u*side*1.78
		_beam(gate,gate-n*4.19,base+.03,base+.03,.27,4.06,MULLION)
		_rib(gate-u*.22,gate+u*.22,floor_y,head,.34,STEEL)
		for k in 3:
			var p := c+u*side*(4.23+k*4.69)-n*1.04
			_rib(p-u*2.28,p+u*2.28,floor_y,head-.12,.14,FOYER if side<0. else BACKLIT)
			_rib(p-u*2.38,p-u*2.21,floor_y,head-.13,.37,MULLION)
			_rib(p-u*.067,p+u*.067,floor_y,head-.17,.25,STEEL)
			_rib(p-u*2.34,p+u*2.34,head-.88,head-.71,.33,MULLION)
			_rib(p-u*2.35,p+u*2.35,floor_y,floor_y+.23,.31,SEAL)
			for j in 4:
				var a := p+u*(j-1.5)*1.14
				_rib(a-u*.021,a+u*.021,floor_y+.18,head-.22,.22,STEEL)
			if side<0.:
				for j in 2:
					var strip := p+u*(j-.5)*2.16
					_rib(strip-u*1.02,strip+u*1.02,head-.65,head-.16,.29,LIGHT_STONE)
		# Pair of recessed escalators visible through the central bay.
		# These are static architectural details off the race surface.
		var run := c+u*side*.71-n*.56
		for i in 12:
			var p := run-n*i*.266
			_beam(p-u*.51,p+u*.51,floor_y-.1,floor_y-.1,.27,.18+i*.174,MULLION)
		for d: float in [-.56,.56]:
			var a := run+u*d
			_beam(a,a-n*3.17,floor_y+.81,floor_y+2.89,.115,.134,STEEL)
			_beam(a,a-n*3.17,floor_y+.96,floor_y+3.04,.082,.093,IRON)
	# The illuminated rear directory is intentionally small. There is
	# no giant street-level sign painted onto the panoramic lift shaft.
	var sign := c-u*9.02-n*.63
	_rib(sign-u*3.49,sign+u*3.49,head-.73,head-.034,.23,MULLION)
	_raised_letters(sign+n*.321,n,head-.392,5.86,.468,.102,"世 界 貿 易 中 心",LIGHT,700,STEEL)
	for k in 3:
		var p := c+n*(.69+.39*k)
		_beam(p-u*1.7,p+u*1.7,base-.33,base-.33,.459,.74-.135*k,PAVING)
		_beam(p-u*1.71+n*.21,p+u*1.71+n*.21,base+.364-.135*k,base+.364-.135*k,.07,.039,STEEL)


func _annex(ring: PackedVector2Array,east: Vector2,rear: Vector2,u: Vector2,n: Vector2,base: float) -> void:
	# The red connecting hall has a continuous dark clerestory and
	# a sawtooth roof. Both step down before the white parking drum.
	var end := ring[5]
	var tail := rear.lerp(ring[2],.497)
	var top := base+16.34
	var crown := top+4.17
	var shell := PackedVector2Array([east,end,tail,rear])
	var arcade := PackedVector2Array([east-n*1.96,end-n*1.96,tail,rear])
	writer._block(st,arcade,base-4.16,base+3.92,SEAL)
	writer._block(st,shell,base+3.91,top,GARNET)
	writer._block(st,shell,top,crown,IRON)
	_rib(east,end,base+3.91,top-.51,.38,OXIDE)
	_rib(east-n*1.89,end-n*1.89,base+.16,base+3.89,.18,BACKLIT)
	_beam(east-n*.69,end-n*.69,base+3.76,base+3.76,2.16,.16,PAVING)
	_beam(east-n*.61,end-n*.61,base-.63,base-.63,2.83,.81,PAVING)
	for k in 8:
		var h := lerpf(base+4.07,top-.51,k/8.)
		_sheet(east+n*.408,end+n*.408,h,h+.029,SPANDREL)
	_rib(east,end,top-.66,top+.12,.83,LIGHT_STONE)
	_rib(east,end,top+.12,top+.33,.63,STEEL)
	_rib(east,end,top+.33,crown,.18,Color("273540",.95))
	_rib(tail,rear,base+.56,crown,.17,OXIDE)
	for j in 9:
		var a := east.lerp(end,j/9.)
		var b := east.lerp(end,(j+1.)/9.)
		var r := rear.lerp(tail,j/9.)
		var s := rear.lerp(tail,(j+1.)/9.)
		_rib(a,a+u*.157,top+.06,crown+.16,.43,STEEL)
		_rib(a,a+u*.047,base+3.92,top-.61,.43,SPANDREL)
		var post := a-n*.82
		_rib(post,post+u*.24,base+.04,base+3.86,.84,MULLION)
		_rib(a-n*1.58,b-n*1.58,base+2.94,base+3.08,.13,STEEL)
		_rib(a-n*1.57,b-n*1.57,base+.17,base+.39,.12,MULLION)
		var centre := a.lerp(b,.54)
		_rib(centre-n*1.67,centre+u*.083-n*1.67,base+.21,base+3.72,.17,MULLION)
		_beam(centre-u*.21-n*.59,centre+u*.21-n*.59,base+3.7,base+3.7,.24,.064,LIGHT)
		if j%2==0:
			for side: float in [-1.,1.]:
				var rail := centre+u*side*.16-n*1.42
				_beam(rail-u*.027,rail+u*.027,base+1.01,base+1.01,.061,1.12,STEEL)
		_quad(_xyz(a,crown+.13),_xyz(b,crown+1.49),_xyz(s,crown+1.49),_xyz(r,crown+.13),Color("788088",.652))
		_reveal_roof_end(a,b,n,crown)
		_beam(b,s,crown,crown,.17,1.53,MULLION)
		for k in 4:
			var y := base+2.08+k*4.53
			_rib(s-u*.14,r+u*.14,y,y+2.95,.28,Color("41454d",.95))
			_rib(s,r,y+3.07,y+3.39,.36,LIGHT_STONE)
	# The street projection is a low, curved ramp in the archive photo,
	# not the high-rise tower. Use all four changes of bearing from the
	# simplified street survey to ease the white parapets onto the tangent.
	var ramp := PackedVector2Array([end,ring[6],ring[7],ring[0],ring[1],ring[2],tail])
	writer._block(st,ramp,base-4.12,base+14.81,Color("45494c"))
	var lane := PackedVector2Array()
	for i in 4:
		var p := ramp[i]
		var q := ramp[i+1]
		var prev := ramp[maxi(0,i-1)]
		var next := ramp[mini(i+2,4)]
		for j in 5:
			lane.append(p.cubic_interpolate(q,prev,next,j/5.))
	lane.append(ring[1])
	for i in lane.size()-1:
		var p := lane[i]
		var q := lane[i+1]
		var axis := p.direction_to(q)
		var out := Vector2(axis.y,-axis.x)
		var t := float(i)/(lane.size()-1)
		var v := float(i+1)/(lane.size()-1)
		_rib(p-axis*.04,q+axis*.04,base+.41,base+14.83,.43,LIGHT_STONE)
		_rib(p-axis*.04,q+axis*.04,base+14.74,base+15.04,.59,STEEL)
		for j in 4:
			var a := base+1.02+3.42*(j+t)
			var b := base+1.02+3.42*(j+v)
			var x := p+out*.59
			var y := q+out*.59
			_quad(_xyz(x,a),_xyz(y,b),_xyz(y,b+.164),_xyz(x,a+.164),MULLION)
			_beam(x,y,a+.16,b+.16,.28,.137,LIGHT_STONE)
		_rib(p-axis*.05,q+axis*.05,base+.03,base+.82,.53,WEATHERED)
	# The east service wall meets the low hotel directly. Keep it on
	# the mapped boundary so it cannot overlap the neighbouring facade.
	_rib(ring[2],tail,base+.24,base+14.91,.14,LIGHT_STONE)
	for j in 9:
		var p := ring[2].lerp(tail,j/9.)
		for i in 4:
			var h := base+1.39+i*3.36
			_rib(p-u*.15,p-u*2.47,h,h+1.73,.29,SHUTTER)
			_rib(p-u*.13,p-u*2.49,h+.8,h+.91,.35,MULLION)


func _reveal_roof_end(a: Vector2,b: Vector2,n: Vector2,y: float) -> void:
	st.set_color(MULLION)
	st.set_normal(_xyz(n,0.))
	st.set_uv(Vector2.ZERO)
	for pt: Vector3 in [_xyz(a,y+.13),_xyz(b,y+.13),_xyz(b,y+1.49)]:
		st.add_vertex(pt)


func _square(west: Vector2,east: Vector2,u: Vector2,n: Vector2,base: float) -> void:
	# The mapped service road is inset from the race course. Drawing the
	# approach only up to the pavement leaves the kerb outside the fence.
	var e := Vector2(108.93,-282.33)
	var w := Vector2(15.86,-278.61)
	var path := Vector2(69.05,-278.64)
	var exit_point := Vector2(104.39,-285.02)
	_beam(w,path,base-1.13,base-1.13,5.46,1.18,Color("514e48"))
	_beam(path,exit_point,base-1.13,base-1.13,5.46,1.17,Color("514e48"))
	_beam(w+n*4.6,path+n*4.6,base-1.28,base-1.28,4.05,1.55,PAVING)
	_beam(path+n*4.6,e+n*3.03,base-1.27,base-1.27,3.77,1.55,PAVING)
	_beam(w+n*2.69,path+n*2.69,base-1.14,base-1.14,.24,1.46,LIGHT_STONE)
	_beam(west-n*2.01,east-n*2.01,base-1.48,base-1.48,5.22,1.88,PAVING)
	_beam(west-n*.19,east-n*.19,base-.44,base-.44,1.49,.69,STEEL)
	_beam(west-n*.11,east-n*.11,base+.18,base+.18,1.27,.14,PAVING)
	# Parked on the service bay behind the kerb and clipped shrubs,
	# not on the racing surface. Reuse the unmarked saloon mesh.
	var fleet := preload("res://tools/guia/forecourt_vehicles.gd").new(writer)
	fleet.parked(st,Vector2(27.28,-279.84),-u,base+.051,3)
	fleet.parked(st,Vector2(49.14,-279.77),-u,base+.051,3)
	for i in 6:
		var p := w.lerp(path,(i+.56)/8.)+n*3.76
		var c := _xyz(p,base+1.68)
		_shaft(p,.667,base+.22,base+.89,OXIDE)
		_shaft(p,.727,base+.87,base+1.01,SPANDREL)
		# Clipped shrubs in the red planters, opposite the round columns.
		for j in 9:
			var a := Vector2.from_angle(j*TAU/9.)
			var b := Vector2.from_angle((j+1)*TAU/9.)
			var stone := c+Vector3.UP*.816
			st.set_color(Color("95a959"))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2.ZERO)
			for pt: Vector3 in [stone,stone+_xyz(a*.206,0.),stone+_xyz(b*.206,0.)]:
				st.add_vertex(pt)
			for k in 5:
				var v := Vector2.from_angle((k-2.5)*.532)*.848
				var z := Vector2.from_angle((k-1.5)*.532)*.848
				var leaf := Color("567329").lightened(.038*k+.014*(j%2))
				_quad(c+_xyz(a*v.x,v.y),c+_xyz(b*v.x,v.y),c+_xyz(b*z.x,z.y),c+_xyz(a*z.x,z.y),leaf)
		for side: float in [-1.,1.]:
			var post := p+u*(side*1.41)
			_shaft(post,.071,base+.21,base+1.19,STEEL,6)
			_shaft(post,.08,base+.93,base+1.037,LIGHT,6)
