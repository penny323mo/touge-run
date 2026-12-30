extends "res://tools/guia/hill_mesh.gd"
## Xin Hua and its street forecourt. Roof elevations are measured from
## a shared pavement datum. The tower height includes its podium.
const XIN_HUA_PODIUM := 18.8
const ALLOY := Color("94938d",.652)
const MARBLE := Color("d6cec6",.795)
const ROSE := Color("b89386",.632)
const STRIPE := Color("914740")
const SAND := Color("d9cebe",.632)
const JAMB := Color("32434f")


func build(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> void:
	st=batch
	var height := roof-base
	var police: float=writer.road[613][1]
	match id:
		654134261:
			_police_entry(ring,police,police+height)
		654134260:
			_police_tower(ring,police+XIN_HUA_PODIUM,police+height)


# Inset face and raised diamond in the plane of a facade.
func _face(a: Vector2,b: Vector2,lo: float,hi: float,d: float,paint: Color) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)*d
	_quad(_xyz(a+n,lo),_xyz(b+n,lo),_xyz(b+n,hi),_xyz(a+n,hi),paint)


func _diamond(p: Vector2,u: Vector2,y: float,w: float,h: float,paint: Color) -> void:
	_quad(_xyz(p-u*w,y),_xyz(p,y-h),_xyz(p+u*w,y),_xyz(p,y+h),paint)


# Xin Hua. The fourth through nineteenth floors occupy the eastern side
# of the long podium. Rows of punched windows dissolve into stepped
# corner glazing near the roof. The white spine projects between reveals.
func _police_tower(ring: PackedVector2Array,lo: float,hi: float) -> void:
	var crown := hi-1.42
	writer._block(st,ring,lo,crown,ROSE)
	_beam(ring[2],ring[3],lo-.27,lo-.27,2.56,.30,PLASTER)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var span := a.distance_to(b)
		var front := i==2
		var bays := 14 if front else 15
		var step := span/bays
		var floor_h := (crown-lo)/16.
		# Corner curtain and pale, almost full-height centre bay.
		for j in bays:
			var p := a+u*step*j
			var q := p+u*step
			var flute := front and j in [3,10]
			var spine := front and j in [6,7]
			var wing := front and j in [4,5,8,9]
			var trim := SAND if wing or spine else ROSE
			var depth := 1.06 if wing or spine else .21
			if flute:
				depth=.065
			_rib(p,q,lo,crown,depth,Color("283f4b") if flute else trim)
			if spine or flute:
				writer._rooms(st,p+n*(depth+.039),q+n*(depth+.039),lo,crown,2,16,ROOM)
				for k: float in [0.,.5]:
					var mullion := p+u*step*k
					_rib(mullion-u*.043,mullion+u*.043,lo,crown,depth+.118,JAMB)
				for k in 16:
					var y := lo+k*floor_h
					_face(p,q,y,y+.095,depth+.072,JAMB)
				continue
			var glass_rows := maxi(1,4-mini(j,bays-j-1)) if i!=0 else 1
			if wing:
				glass_rows=3
			var change := crown-floor_h*glass_rows
			var reveal := step*.134
			for k in 16-glass_rows:
				var bottom := lo+floor_h*(k+.26)
				var top := lo+floor_h*(k+.85)
				var sill := p+u*reveal
				var jamb := q-u*reveal
				_face(sill,jamb,bottom-.062,top+.093,depth+.034,JAMB)
				var inset := n*(depth+.074)
				writer._rooms(st,sill+inset+u*.076,jamb+inset-u*.076,bottom,top,2,1,Color("475e6c"))
				var mid := p.lerp(q,.5)
				_face(mid-u*.029,mid+u*.029,bottom,top,depth+.104,JAMB)
			writer._rooms(st,p+n*(depth+.04),q+n*(depth+.04),change,crown,2,glass_rows,Color("54778c"))
			for k: float in [0.,.5]:
				var bar := p+u*step*k
				_rib(bar-u*.047,bar+u*.047,change,crown,depth+.101,JAMB)
			for k in glass_rows:
				var line := change+floor_h*k
				_face(p,q,line,line+.113,depth+.077,JAMB)
		_rib(a,b,crown-.24,crown,.35,Color("c9b2a0"))
	var left := ring[2].lerp(ring[3],4./14.)
	var right := ring[2].lerp(ring[3],10./14.)
	var across := left.direction_to(right)
	var outward := Vector2(across.y,-across.x)
	_beam(left-outward*.65,right-outward*.65,crown,crown,3.40,.74,SAND)
	for i in 8:
		var rib := left.lerp(right,i/7.)
		_beam(rib-outward*3.13,rib+outward*1.44,crown+.59,crown+.59,.23,.83,ALLOY)


# The white pergolas are open at the kerb. Narrow patches of foliage
# grow over the wire trellis, leaving the centre portico unobstructed.
func _pergola(a: Vector2,b: Vector2,g: float) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var count := maxi(1,roundi(a.distance_to(b)/5.20))
	var top := g+3.03
	for j in count+1:
		var post := a.lerp(b,float(j)/count)
		_rib(post-u*.083,post+u*.083,g-.17,top+1.12,.19,WHITE)
		_beam(post,post-n*2.56,top,top,.142,.153,WHITE)
		_beam(post,post-n*2.48,top+1.02,top+.08,.067,.068,WHITE)
		if j<count:
			var end := a.lerp(b,(j+1.)/count)
			# A climbing trellis, with daylight through the trailing edge.
			for k in range(1,6):
				var bar := post.lerp(end,k/6.)
				_beam(bar,bar-n*2.48,top+.022,top+.022,.058,.066,WHITE)
			var seed_id := 93*j+roundi(post.x*13.)
			for k in 17:
				var along := post.lerp(end,(k+.38)/17.)
				_vine(along,u,n,top+.21,k+seed_id)
	for k in [0.,1.21,2.46]:
		_beam(a-n*k,b-n*k,top-.02,top-.02,.14,.175,WHITE)


# Clusters have a lit ridge, a darker underside and a few trailing
# leaf sprays. Unequal lengths break up the straight edge of the trellis.
func _vine(p: Vector2,u: Vector2,n: Vector2,h: float,seed_id: int) -> void:
	for row in 3:
		var t := seed_id*3.687+row*18.353
		var bend := sin(t*1.79)
		var w := .245+.092*cos(t*2.76)
		var base := p-n*(row*.80+.38+.19*bend)
		var d := .46+.19*sin(t*.929)
		var rise := h+.037+.095*bend
		var a := _xyz(base-u*w,rise-.03)
		var b := _xyz(base+n*d,rise-.115-.28*maxf(0.,cos(t)))
		var c := _xyz(base+u*w,rise+.02)
		var e := _xyz(base-n*d,rise-.065)
		var crown := _xyz(base-u*(.11*bend),rise+.13+.11*sin(t))
		var green := Color("3c5928").lerp(Color("90aa4d"),.43+.34*cos(t+1.24))
		_quad(a,b,c,crown,green.darkened(.17))
		_quad(c,e,a,crown,green)
		if row==0:
			var tip := b-Vector3.UP*(.08+.52*maxf(0.,sin(t*3.)))
			var l := _xyz(u*.082,0.)
			_quad(b-l,b+Vector3.UP*.082,b+l,tip,green.darkened(.12))


# The mapped street wall belongs to the upper storeys. Below it the two
# parallel carriageways are open. World Z decreases towards the lobby.
# See ways 654134262, 408278865 and 1113048054.
const PORTLAND := Color("d7cec2",.632)
const FASCIA := Color("d6cfca",.632)
const PLASTER := Color("e0ddd5",.692)
const CEILING := Color("efe9db",.692)
const PORTAL := Color("393334",.652)
const STAINLESS := Color("aeb3b5",.652)
const ENTRANCE := Color("302d28",.672)
const CHINA := Color("b3a996",.612)
const TERRACOTTA := Color("935d4e",.612)
const GLAZE := Color("364248",.95)
const DEEP_BRASS := Color("a77736",.652)
const CENTRE := -23.72


func _police_entry(ring: PackedVector2Array,g: float,join: float) -> void:
	# Two long slots in plan. The outer lane is uncovered. The inside
	# lane bends out through the western corner beyond the last pier.
	var deck := g+5.86
	var upper := g+11.55
	var back := ring.duplicate()
	back[3]=Vector2(12.63,-324.44)
	back[4]=Vector2(-56.12,-324.44)
	back[5]=Vector2(-67.19,-321.31)
	writer._block(st,back,g-5.4,deck,Color("4e4741",.632))
	var high := ring.duplicate()
	high[3].y=-315.18
	high[4].y=-315.18
	writer._block(st,high,deck+.25,join,ROSE)
	# The covered lane has no glass end walls. Side streets reveal the
	# white horizontal bands on the return of the upper plinth.
	for i in [1,2,5]:
		var p := high[i]
		var q := high[(i+1)%high.size()]
		var axis := p.direction_to(q)
		var side := Vector2(axis.y,-axis.x)
		var levels := 2 if i==2 else 3
		var rise := (join-upper-.48)/float(levels)
		for j in levels:
			var y := upper+.29+rise*j
			writer._rooms(st,p+side*.046,q+side*.046,y+.24,y+rise-.7,18,1,Color("344750"))
			_rib(p,q,y+rise-.77,y+rise-.52,.31,FASCIA)
		for j in 15:
			var pin := p.lerp(q,j/14.)
			_rib(pin-axis*.2,pin+axis*.2,upper,join-.28,.23,ROSE)
	# Long dark recess and separate garden terrace to the west of the
	# thinner vertical spine. The upper street glass stops at the axis.
	var east := Vector2(12.93,-315.18)
	var west := Vector2(-60.54,-315.18)
	var seam := Vector2(CENTRE,-315.18)
	_rib(east,seam,upper,join-.44,.055,GLAZE)
	for j in 13:
		var pin := east.lerp(seam,j/12.)
		_rib(pin-Vector2(.27,0),pin+Vector2(.27,0),upper,join,.3,ROSE)
	_rib(east,seam,upper+2.74,upper+3.6,.34,ROSE)
	_rib(seam,west,upper,join-.56,.08,Color("233437",.95))
	for i in 14:
		var pin := seam.lerp(west,i/13.)
		_rib(pin-Vector2(.13,0),pin+Vector2(.13,0),upper,join-.61,.17,PORTAL)
	_rib(seam,west,join-.7,join,.63,PORTLAND)
	# Chamfered coping returns at each side of the opening.
	var left := CENTRE-5.3
	var right := CENTRE+5.3
	for span: Array in [[Vector2(13.01,-343.2),Vector2(13.01,-314.68),3],
			[Vector2(13.01,-314.68),Vector2(11.56,-313.22),0],
			[Vector2(11.56,-313.22),Vector2(right,-313.22),3],
			[Vector2(left,-313.22),Vector2(-60.63,-313.22),3],
			[Vector2(-60.63,-313.22),Vector2(-66.97,-316.8),1]]:
		_fascia(span[0],span[1],deck,upper,span[2])
	_court_surface(g)
	_entry_columns(g,deck)
	_lobby(g,deck)
	_court_roof(deck,upper)
	_apron(g)


func _fascia(p: Vector2,q: Vector2,lo: float,hi: float,jewels: int) -> void:
	var u := p.direction_to(q)
	var n := Vector2(u.y,-u.x)
	_rib(p-n*2.23,q-n*2.23,lo,hi,2.23,FASCIA)
	for band in [lo+.53,hi-.89]:
		_rib(p,q,band,band+.27,.047,STRIPE)
	_rib(p,q,lo+.013,lo+.14,.028,STAINLESS)
	_rib(p,q,hi-.16,hi+.046,.135,PORTLAND)
	for k in jewels:
		var c := p.lerp(q,(k+.5)/jewels)+n*.051
		_diamond(c,u,(lo+hi)*.5,.62,.72,STRIPE)


func _court_surface(g: float) -> void:
	# Raised street level spans the slope beneath the building. The
	# asphalt forecourt stops at the barrier, with stone at the apron.
	_box(Vector2(-24.6,-313.46),83.1,19.26,g-3.24,g+.052,Color("524f4c",.692))
	_box(Vector2(-24.,-318.53),75.5,11.67,g+.054,g+.129,CHINA)
	_box(Vector2(-65.31,-310.01),14.75,11.98,g-2.77,g+.047,Color("565351",.692))
	# Terracotta bands in the small ivory pavers under the porte-cochere.
	for z: float in [-313.76,-314.33,-320.82,-321.4,-323.33]:
		_box(Vector2(-24.,z),75.,.174,g+.126,g+.135,TERRACOTTA)
	for i in 17:
		var x := CENTRE+(i-8)*4.34
		_box(Vector2(x,-317.58),.166,6.31,g+.123,g+.136,TERRACOTTA)
	for i in 8:
		var x := CENTRE+(i-3.5)*8.68
		for z: float in [-316.84,-318.45]:
			_box(Vector2(x,z),.64,.075,g+.131,g+.144,Color("cfb670"))
	# Steel drainage channel on the outside of the apron.
	_box(Vector2(-24.3,-312.57),75.9,.21,g+.032,g+.069,PORTAL)
	for i in 56:
		_box(Vector2(12.85-i*1.35,-312.57),.064,.19,g+.064,g+.078,STAINLESS)


func _entry_columns(g: float,deck: float) -> void:
	# The wider opening frames the steps. The tile surrounds project
	# beyond the darker column shaft at both the top and the footing.
	for side: float in [-1.,1.]:
		for j in 5:
			var p := Vector2(CENTRE+side*(5.19+j*7.13),-314.64)
			_box(p,1.08,1.13,g+.12,deck+.11,PORTLAND)
			_box(p,1.18,1.23,g+.12,g+.49,Color("847567",.632))
			_box(p,1.16,1.22,deck-.32,deck+.04,FASCIA)
			_box(p+Vector2(-.28*side,.572),.057,.052,g+.58,deck-.37,STAINLESS)
			if j==0:
				_box(p+Vector2(0.,.59),.32,.094,g+2.62,g+3.39,PORTAL)
				_box(p+Vector2(0.,.65),.19,.084,g+2.74,g+3.3,LIGHT)
	# Stainless handrail and pale contrasting nosings run the full
	# width of the inclined approach without reaching into the lane.
	for j in 6:
		var a := Vector2(CENTRE,-320.08-j*.348)
		var top := g+.13+.147*(j+1)
		_box(a,10.2-j*.053,.359,g+.105,top,Color("a8a29b",.692))
		_box(a+Vector2(0.,.173),10.21-j*.053,.044,top-.048,top,IVORY)
	_box(Vector2(CENTRE,-323.06),10.16,2.13,g+.09,g+1.016,Color("c4b9ac",.692))
	for side: float in [-1.,1.]:
		var p := Vector2(CENTRE+side*4.68,-319.92)
		for j in 3:
			var x := p+Vector2(0.,-.97*j)
			_post(x,g+.24+.38*j,g+1.18+.38*j,.043,STAINLESS)
		_beam(p,p+Vector2(0.,-1.97),g+1.16,g+1.94,.083,.079,STAINLESS)


func _lobby(g: float,deck: float) -> void:
	# The dark portal and the glass behind it can be seen through both
	# ranks of columns. Side doors alternate with darker stone recesses.
	for i in 9:
		var x := CENTRE+(i-4)*7.28
		if i==4:
			continue
		var p := Vector2(x,-324.34)
		_box(p,7.29,.26,g+.13,deck+.02,Color("463e38",.632))
		_box(p+Vector2(0.,.26),5.52,.39,g+.3,deck-.88,GLAZE if i%3 else ENTRANCE)
		_box(p+Vector2(0.,.48),5.76,.16,g+.21,g+.51,STAINLESS)
		for k in range(-2,3):
			_box(p+Vector2(1.34*k,.53),.074,.19,g+.34,deck-.81,PORTAL)
	var c := Vector2(CENTRE,-323.79)
	_box(c,10.58,.83,g+.88,deck+.18,PORTLAND)
	_box(c+Vector2(0.,.49),9.66,.28,g+1.01,deck-.31,ENTRANCE)
	for s: float in [-1.,1.]:
		var post := c+Vector2(s*2.65,.77)
		_box(post,.36,.39,g+.99,g+4.24,PORTAL)
		_box(post+Vector2(s*2.14,0.),.41,.32,g+.86,deck,FASCIA)
		_box(post+Vector2(-s*1.43,-.013),.076,.29,g+1.,g+3.58,PORTAL)
		_box(post+Vector2(-s*2.45,.15),.045,.12,g+1.87,g+2.69,DEEP_BRASS)
		_box(post+Vector2(s*.94,.12),.98,.09,g+1.38,g+2.12,Color("70482e",.652))
	_box(c+Vector2(0.,.75),9.7,.36,g+3.47,g+3.69,PORTAL)
	var last := c+Vector2(-2.65,.83)
	var prev := g+4.13
	for i in range(1,15):
		var v := PI*i/14.
		var p := c+Vector2(-cos(v)*2.65,.83)
		var y := g+4.13+sin(v)*1.23
		_beam(last,p,prev,y,.43,.30,PORTAL)
		_beam(last+Vector2(0.,.218),p+Vector2(0.,.218),prev+.094,y+.094,.037,.047,DEEP_BRASS)
		last=p
		prev=y
	# Architectural medallion in the entry transom. No organisational
	# crest, seal or identification numbers are taken from the source.
	_box(c+Vector2(0.,1.12),.94,.14,g+4.75,g+5.75,DEEP_BRASS)
	var centre := _xyz(c+Vector2(0.,1.2),g+5.33)
	for i in 24:
		var a := TAU*i/24.
		var n := Vector3(sin(a),cos(a),0.)
		var side := Vector3(n.y,-n.x,0.)
		var tip := centre+n*(.433 if i%2 else .394)
		_quad(centre+n*.16-side*.057,centre+n*.16+side*.057,tip+side*.012,tip-side*.012,Color("98763e",.592))
		var inner := centre+Vector3.BACK*.014
		var end := inner+n*.224
		_quad(inner-side*.012,end-side*.033,end+side*.033,inner+side*.012,Color("254732",.652))
	for x in [CENTRE-4.38,CENTRE+4.38]:
		_box(Vector2(x,-322.41),.32,.28,g+.97,g+1.34,STAINLESS)
		_box(Vector2(x,-322.24),.19,.07,g+1.11,g+1.22,LIGHT)


func _court_roof(deck: float,upper: float) -> void:
	# Tile ceiling, recessed coffer lamps and glazed portico. The large
	# central skylight is framed separately from the opaque ceiling.
	_box(Vector2(-24.14,-321.17),74.43,6.46,deck-.079,deck+.25,CEILING)
	for s: float in [-1.,1.]:
		var a: float = CENTRE+s*5.26
		var b := 12.80 if s>0. else -61.36
		_box(Vector2((a+b)*.5,-315.59),absf(a-b),4.91,deck-.08,deck+.28,CEILING)
	for i in range(-4,5):
		var x := CENTRE+i*8.02
		var z := -319.37 if not i else -318.68
		_fixture(Vector2(x,z),deck-.094)
		for side: float in [-1.,1.]:
			var p := Vector2(x+side*1.88,-315.28)
			if i:
				_box(p,.23,.23,deck-.135,deck-.068,PORTAL)
				_ceiling_panel(p,.165,.17,deck-.157,deck-.121)
	var c := Vector2(CENTRE,-313.24)
	_box(c+Vector2(0.,-2.18),10.62,5.32,deck+.136,deck+.27,GLAZE)
	for k in range(-5,6):
		var p := c+Vector2(k*1.02,.31)
		_beam(p,p+Vector2(0.,-5.12),deck+.012,deck+.012,.085,.14,STAINLESS)
	for i in 4:
		_box(c-Vector2(0.,i*1.31+.58),10.46,.074,deck-.02,deck+.126,PORTAL)
	# The stone gable has a second, shallow plane behind the arch and
	# a continuous burgundy band from the parapet to the apex.
	_box(c+Vector2(0.,-2.17),10.67,1.58,deck+.264,upper-.16,FASCIA)
	for side: float in [-1.,1.]:
		var heel := c+Vector2(side*5.34,-.98)
		var pin := c+Vector2(side*3.47,-.98)
		var peak := c+Vector2(0.,-.98)
		var shoulder := upper-1.50
		var hip := upper-.06
		_beam(heel,pin,shoulder,hip,2.08,1.54,FASCIA)
		_beam(pin,peak,hip,upper+1.44,2.08,1.54,FASCIA)
		_beam(heel,pin,shoulder+.71,hip+.71,2.16,.27,STRIPE)
		_beam(pin,peak,hip+.71,upper+2.15,2.16,.27,STRIPE)
		# Soffit returns darken gradually towards the back of this bay.
		_box(c+Vector2(5.22*side,-.85),.23,2.46,deck+.23,shoulder+.62,PORTLAND)
		_box(c+Vector2(5.22*side,-.25),.19,1.97,deck-.10,deck+1.1,FASCIA)
	_box(c+Vector2(0.,.50),11.01,.54,deck-.17,deck+1.14,FASCIA)
	_box(c+Vector2(0.,.50),11.07,.61,deck+1.04,deck+1.256,STRIPE)
	_box(c+Vector2(0.,.51),10.83,.56,deck-.18,deck-.094,STAINLESS)
	# Short angled side mullions carrying the square glazed canopy.
	for side: float in [-1.,1.]:
		for k in 4:
			var x: float = CENTRE+side*(4.68-k*.67)
			_beam(Vector2(x,-312.96),Vector2(x,-315.16),deck+.01,deck+.976,.085,.119,STAINLESS)
			_box(Vector2(x,-314.03),.093,2.33,deck-.055,deck+.031,PORTAL)
	_raised_letters(c+Vector2(-3.07,.893),Vector2.DOWN,deck+.46,4.,.729,.132,"司 法 警 察 局",Color("daa148",.592),650,Color("72421f",.652))
	_raised_letters(c+Vector2(2.03,.89),Vector2.DOWN,deck+.454,5.83,.60,.123,"POLÍCIA JUDICIÁRIA",Color("daa148",.592),600,Color("794b2b",.652))


func _fixture(p: Vector2,y: float) -> void:
	# A cut-corner mirrored tray casts a narrow shadow around its lamps.
	var points := PackedVector2Array()
	for corner in [Vector2(-1.51,-.79),Vector2(-1.14,-1.18),Vector2(1.14,-1.18),Vector2(1.51,-.79),Vector2(1.51,.79),Vector2(1.14,1.18),Vector2(-1.14,1.18),Vector2(-1.51,.79)]:
		points.append(p+corner)
	for i in points.size():
		var a := points[i]
		var b := points[(i+1)%points.size()]
		_beam(a,b,y-.19,y-.19,.084,.215,PORTAL)
	_box(p,2.48,2.11,y-.084,y+.027,PORTAL)
	for i in range(-2,3):
		for j in [-1.,0.,1.]:
			var q := p+Vector2(i*.525,j*.64)
			_box(q,.422,.41,y-.19,y-.064,STAINLESS)
			_ceiling_panel(q,.361,.343,y-.215,y-.186)


func _apron(g: float) -> void:
	var surface := g+.052
	# Parking bays facing the building. Keep the front passenger aisle
	# and the curb on the track side separate from both circulation lanes.
	for j in range(-12,13):
		if j in [-6,-5,-4,-3]:
			continue
		var x := CENTRE+2.54*j
		_box(Vector2(x,-306.96),.074,4.91,surface-.01,surface+.019,IVORY)
		_box(Vector2(x+1.27,-309.40),2.54,.065,surface-.01,surface+.019,IVORY)
	for s: float in [-1.,1.]:
		var from := CENTRE+s*7.81
		var to := CENTRE+s*30.78
		if s<0.:
			from = CENTRE-16.88
		# White overhead lattice with a climbing vine. Deliberate breaks
		# keep the central four bays and the angled minibus stand open.
		_pergola(Vector2(maxf(from,to),-304.42),Vector2(minf(from,to),-304.42),surface)
		var centre := Vector2((from+to)*.5,-304.48)
		_box(centre,absf(from-to),.56,surface,surface+.36,PORTLAND)
		_box(centre,absf(from-to)-.16,.48,surface+.36,surface+.65,Color("546832"))
	# Raised barrier arms stand clear of each traffic lane.
	for p in [Vector2(6.07,-309.49),Vector2(-65.23,-313.52)]:
		_box(p,.36,.41,surface,surface+1.16,Color("a94b39"))
		_box(p,.38,.42,surface+1.04,surface+1.22,IVORY)
		_box(p,.114,.131,surface+1.22,surface+4.33,IVORY)
		for j in 5:
			_box(p,.126,.145,surface+1.36+j*.60,surface+1.63+j*.60,Color("a63a31"))
	# Compact kerb islands and ramp cuts remain outside the two drives.
	for x in [-60.8,10.8]:
		var p := Vector2(x,-306.9)
		_box(p,2.51,4.11,surface,surface+.22,PORTLAND)
		_box(p,2.31,3.94,surface+.22,surface+.63,Color("4d6339"))
	# Generic regional silhouettes. No copied badges, numbers or plates.
	var vehicles := preload("res://tools/guia/forecourt_vehicles.gd").new(writer)
	for row in [[-27.54,-306.85,.01,0],[-24.92,-306.91,-.024,0],
			[-22.41,-306.93,.025,1],[-19.88,-306.91,0.,1],[-35.48,-306.92,-1.158,2],
			[-14.84,-307.03,.012,3],[-7.27,-307.13,-.036,0],[-2.11,-307.06,.023,3],
			[-47.88,-307.08,.008,3]]:
		vehicles.parked(st,Vector2(row[0],row[1]),Vector2.UP.rotated(row[2]),surface,row[3])
