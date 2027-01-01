"""Muk Min Ha terraces and the low houses in the Chuen Lung bend.

Building IDs, plans and main levels come from iB1000 via CSDI, © Hong Kong
SAR Government. See TWISK_ARCHITECTURE.md. Recesses, trims and equipment are
artistic estimates. All details, including roof access, stay below the measured
top. Axes in this file are horizontal metres on the actual frontage.
"""
import numpy as np
import shapely as sh

from geo import unit, xyz
from model import UP, front, point, rectangle, v3, vary


# House numbers 1–16 on sheet 7-SW-16A, grouped by shared party walls.
ROWS = ((4253,4252,4249,4245),(4244,4243,4242,4240),(4239,4238),(4234,4231),(4229,4228,4226,4224))
ROW = {}
for group in ROWS:
    for key in group:
        ROW[f"110000{key}"] = (len(ROW)+1,key==group[0],key==group[-1])

# Outward directions distinguish the facade seen on approach from the face
# nearest the centreline. Select actual polygon edges, never a rectangle fit.
# Directions of principal face and return, floors, tile colour, treatment.
VILLAGE = {
    "1100000451": ((-1,-.16),(.13,-1),2,1,"eaves"),
    "1100000481": ((-1,-.29),(.32,-1),2,2,"green"),
    "1100000440": ((-.29,-1),(-1,.29),3,3,"sills"),
    "1100000438": ((-.3,-1),None,2,4,"sills"),
    "1100000384": ((-1,.19),(-.19,-1),2,0,"landing"),
    "1100000360": ((-.76,-.65),(.66,-.75),2,2,"loggia"),
    "1100000387": ((-.91,-.41),(.40,-.92),2,1,"eaves"),
    "1100000354": ((.34,-.94),(-.93,-.37),2,4,"eaves"),
    "1100000358": ((.27,-.96),(-.95,-.30),3,0,"pink"),
    "1100000369": ((.27,-.96),None,2,3,"sills"),
    "1100000371": ((.30,-.95),(-.96,-.29),2,1,"sills"),
    "1100000378": ((.29,-.96),None,3,2,"loggia"),
}
TILES = ((.754,.714,.644),(.648,.672,.646),(.76,.705,.557),(.634,.604,.554),(.657,.704,.673))
GLASS = ((.137,.207,.221),(.124,.178,.181),(.182,.263,.277),(.158,.219,.198))
WHITE = (.757,.754,.703)
PINK = (.741,.428,.476)
GREEN = (.144,.313,.258)
SHEET = (.359,.466,.504)
STEEL = (.366,.389,.356)
UV = ((0,0),(1,0),(1,1),(0,1))


class Face:
    """Horizontal distance runs left to right as seen from outside. Depth is positive out."""
    def __init__(self, mesh, left, right, base, wall):
        self.mesh,self.left,self.base,self.wall = mesh,left,base,wall
        self.w = np.linalg.norm(right-left)
        self.u = unit(right-left)
        self.n = front(self.u)

    def plan(self, x, depth=0.):
        return self.left + self.u*x + self.n*depth

    def panel(self, a, b, lo, hi, colour, mat=28, depth=0.):
        p,q = self.plan(a,depth),self.plan(b,depth)
        if mat==29:
            # One stable glass tint for a whole pane. Balconies on the same
            # storey need not all draw their curtains or light up together.
            seat = round(4*p[0])*59+round(4*p[1])*37+round(4*lo)*31
            colour = (colour[0],colour[1],colour[2]+(seat%13-6)/255.)
        if mat in (29,32):
            self.mesh.patch([point(p,lo),point(q,lo),point(q,hi),point(p,hi)],v3(self.n),colour,mat,uv=UV)
        else:
            # One linear grade across a storey, including both sides of every jamb.
            shade = tuple(.828+.015*(y-self.base) for y in (lo,hi))
            self.mesh.wall(p,q,lo,hi,self.n,colour,mat,shade=shade,uv0=(a,lo-self.base))

    def opening(self, a, b, lo, hi, recess, panes, colour):
        """Four reveals around a real void. No wall or decal behind the glazing."""
        p,q = self.plan(a),self.plan(b)
        r,s = self.plan(a,-recess),self.plan(b,-recess)
        for out,inside,n in ((p,r,self.u),(q,s,-self.u)):
            self.mesh.patch([point(out,lo),point(inside,lo),point(inside,hi),point(out,hi)],
                            v3(n),self.wall,28,shade=(.77,.43,.49,.87))
        for y,n,tone in ((lo,UP,.88),(hi,-UP,.52)):
            self.mesh.patch([point(p,y),point(q,y),point(s,y),point(r,y)],n,vary(self.wall,tone),0)
        if not panes:
            # Frosted sidelight and transom, with a solid kick panel below.
            self.panel(a,b,hi-.36,hi,GLASS[1],29,-recess)
            if b-a>1.1:
                split = a+.335
                self.panel(a,split,lo,lo+.45,colour,1,-recess)
                self.panel(a,split,lo+.45,hi-.36,GLASS[3],29,-recess)
                a = split
            self.panel(a,b,lo,hi-.36,colour,0,-recess)
        else:
            span = (b-a)/panes
            for j in range(panes):
                x = a+j*span
                if j:
                    self.panel(x,x+.16,lo,hi,vary(self.wall,.61),28,-recess)
                self.panel(x+(.16 if j else 0.),x+span,lo,hi,colour,29,-recess)

    def course(self, low, high, openings):
        cursor = 0.
        for a,b,lo,hi,depth,count,colour in sorted(openings):
            if not (cursor<a<b<self.w and low<lo<hi<high):
                raise ValueError("Aperture outside measured wall")
            self.panel(cursor,a,low,high,self.wall)
            self.panel(a,b,low,lo,self.wall)
            self.panel(a,b,hi,high,self.wall)
            self.opening(a,b,lo,hi,depth,count,colour)
            cursor = b
        self.panel(cursor,self.w,low,high,self.wall)

    def awning(self, a, b, y, reach, tint=SHEET, sill=False):
        """Projecting ledge or sloping sheet with a turned lip and shaded underside."""
        p,q,r,s = self.plan(a),self.plan(b),self.plan(b,reach),self.plan(a,reach)
        drop = .012 if sill else reach*.27
        top = np.array([point(p,y),point(q,y),point(r,y-drop),point(s,y-drop)])
        lower = top-UP*.074
        self.mesh.patch(top,UP,tint,31 if sill else 30)
        self.mesh.patch(lower,-UP,vary(tint,.59),0)
        for j,n in ((1,self.u),(2,self.n),(3,-self.u)):
            k = (j+1)%4
            self.mesh.patch([lower[j],lower[k],top[k],top[j]],v3(n),vary(tint,.89),1)

    def ac(self, x, y):
        """The grille replaces the outer face of the condenser housing."""
        a,b = x-.383,x+.383
        p,q,r,s = self.plan(a),self.plan(b),self.plan(b,.385),self.plan(a,.385)
        for left,right,n in ((p,s,-self.u),(q,r,self.u)):
            self.mesh.wall(left,right,y,y+.53,n,WHITE,1)
        self.mesh.patch(xyz(np.array([p,q,r,s]),y),-UP,STEEL,1)
        self.mesh.patch(xyz(np.array([p,q,r,s]),y+.53),UP,WHITE,1)
        self.panel(a,b,y,y+.53,(.646,.65,.606),32,.385)

    def railing(self, a, b, depth, base):
        """Slim handrail standing on the low masonry upstand."""
        self.mesh.box(self.plan(.5*(a+b),depth),self.u,b-a,.057,base+.177,.055,WHITE,1,bottom=True)
        for x in np.linspace(a+.05,b-.05,1+round((b-a)/1.65)):
            self.mesh.post(self.plan(x,depth),base,.177,.036,STEEL,1,4)

    def balcony(self, a, b, y, tint, depth, curved, end=None, *, on_piers=False):
        """Cantilever slab and a hollow balustrade. Rounded returns on the terraced row."""
        def outline(inset):
            l,r,d = a+inset,b-inset,depth-inset
            if end is not None:
                corner = self.plan(self.w)
                if np.linalg.norm(corner-end.left)>.004:
                    raise ValueError("End wall must share the street corner")
                # Follow the true corner angle. End each arm back at the
                # corresponding wall, with no second slab crossing the first.
                reach = 4.83-inset
                return np.array([self.plan(l),self.plan(l,d),
                    corner+self.n*d,corner+unit(self.n+end.n)*d,corner+end.n*d,
                    end.plan(reach,d),end.plan(reach)])
            if curved:
                radius = depth*.83-inset
                arc = np.linspace(0.,np.pi*.5,3)
                left = [(l+radius*(1.-np.cos(t)),d+radius*(np.sin(t)-1.)) for t in arc]
                path = [(l,0.),*left,*[(l+r-x,v) for x,v in reversed(left)],(r,0.)]
            else:
                path = [(l,0.),(l,d),(r,d),(r,0.)]
            return np.array([self.plan(x,v) for x,v in path])
        outer,inner = outline(0.),outline(.12)
        rail = y+.83
        for j in range(len(outer)-1):
            p,q,r,s = outer[j],outer[j+1],inner[j+1],inner[j]
            n = front(unit(q-p))
            self.mesh.wall(p,q,y-.155,rail,n,tint,31,shade=(.72,1.))
            self.mesh.wall(s,r,y,rail,-n,vary(tint,.71),31)
            self.mesh.patch(xyz(np.array([p,q,r,s]),rail),UP,WHITE,1)
        # Cap only over open glass recesses. At a solid pier the wall
        # already closes the end of the rail, including on the return arm.
        caps = (0,) if end is not None else (0,-1)
        for j in (() if on_piers else caps):
            self.mesh.wall(outer[j],inner[j],y,rail,-self.n,tint,31)
        if end is not None:
            inner = np.vstack((inner,end.left))
            outer = np.vstack((outer,end.left))
        self.mesh.roof(sh.Polygon(inner),y,vary(self.wall,.63))
        self.mesh.roof(sh.Polygon(outer),y-.155,vary(self.wall,.57),underside=True)


def windows(face, bottom, base, top, floors, seed, entry=False, sills=False):
    """Different bay widths and cast-shadow depths on the return and lane elevations."""
    bays = max(1,round(face.w/2.81))
    spacing = face.w/bays
    for i in range(floors):
        h = (top-base)/floors
        level = base+i*h
        slots = []
        for j in range(bays):
            x = (j+.5)*spacing
            if entry and not i and j==seed%bays:
                slots.append((x-.58,x+.58,base+.09,base+min(h*.84,2.46),.3,0,(.27,.246,.189)))
            else:
                half = min(1.054,spacing*(.26+.043*((j+seed)%3)))
                tone = GLASS[(seed+2*j+i)%len(GLASS)]
                slots.append((x-half,x+half,level+h*.28,level+h*.79,.135+.044*(seed%3),1,tone))
                if sills:
                    face.awning(x-half-.105,x+half+.105,level+h*.28,.205,WHITE,sill=True)
        face.course(level if i else bottom,level+h,slots)


def first_return(face, bottom, base, rim):
    """The corner at the entrance to Muk Min Ha, visible before the facades."""
    h = (rim-base)/3
    face.course(bottom,base+h,[
        (.96,2.65,base+.098,base+2.19,.57,0,(.205,.232,.204)),
        (3.14,4.58,base+.76,base+2.1,.19,1,GLASS[2]),
        (7.23,8.66,base+1.1,base+2.05,.22,1,GLASS[1])])
    for i in (1,2):
        level = base+i*h
        face.course(level,level+h,[
            (1.026,4.55,level+.087,level+2.055,.745,2,GLASS[(i+2)%4]),
            (7.23,8.66,level+.94,level+2.065,.21,1,GLASS[i])])
        face.awning(5.02,face.w-.035,level+.044,.215,WHITE,sill=True)
    face.awning(.075,5.07,rim-.171,.94,SHEET)
    face.awning(5.18,face.w-.045,rim-.062,.336,WHITE,sill=True)
    face.ac(6.013,base+1.48*h)
    face.mesh.post(face.plan(9.56,.287),bottom,rim-bottom-.16,.065,STEEL,1,4)


def row_end(face, bottom, base, rim, seed):
    """A stair light and a living-room bay on the exposed gable of each run."""
    h = (rim-base)/3
    left = face.n[0]>0.
    def offset(f):
        return (f if left else 1.-f)*face.w
    stair,bay = offset(.735+.021*(seed%3)),offset(.276)
    # Side setbacks vary with the pitch of the measured party walls.
    for i in range(3):
        y = base+i*h
        half = .88+.054*((seed+i)%3)
        face.course(y if i else bottom,y+h,[
            (stair-.519,stair+.519,y+1.11,y+2.08,.183,1,GLASS[(i+seed+2)%4]),
            (bay-half,bay+half,y+.79,y+2.09,.22,1,GLASS[(i+seed)%4])])
        if i==1 or (i==2 and left):
            face.awning(.035,face.w-.035,y+.035,.192,WHITE,sill=True)
    face.awning(.018,face.w-.018,rim-.042,.365,WHITE,sill=True)
    if left:
        face.ac(offset(.48),base+1.35*h+.27*(seed%2))
    x = offset(.876)
    # Stand the drain clear of both drip courses under the deeper cornice.
    face.mesh.post(face.plan(x,.275),bottom,rim-bottom-.124,.061,STEEL,1,4)


def row_front(face, bottom, base, rim, seed, end):
    """Two occupied loggias above an entrance. Recesses stay inside the survey."""
    h = (rim-base)/3
    windows(face,bottom,base,base+h,1,seed,entry=True,sills=seed in (1,5,7,9,13))
    pier = 1.18+.077*(seed%3)
    a,b = (.22,face.w-pier) if seed%2 else (pier,face.w-.22)
    tint = {4:(.686,.509,.482),7:(.724,.611,.565),13:(.532,.676,.608)}.get(seed,WHITE)
    for i in (1,2):
        level = base+i*h
        y = level+.087
        head = level+h-.445
        shade = .72+.083*((i+seed)%3)
        face.course(level,level+h,[(a,b,y,head,shade,2,GLASS[(i+seed)%4])])
        rounded = seed in (2,5,9,13) or i==2 and seed in (3,10,16)
        if seed==1:
            face.balcony(a,b,y,WHITE,.94,False,end)
        else:
            face.balcony(a,b,y,tint,.71+.07*(seed%3),rounded)
        if (i+seed)%3==0:
            face.ac(face.w-.649 if seed%2 else .649,y+.286)
        if i==2 and seed%3!=2:
            face.awning(a-.088,b+.088,head+.217,.936,GREEN if seed in (6,10) else SHEET)


def gallery(face, floor, ceiling, seed, style):
    """A sheltered upper room opens onto a real recessed balcony."""
    if style=="landing":
        # At 1D the approach looks down into a deep loggia. Leave room for
        # the entrance, a shaded condenser and masonry between the windows.
        lo = floor+.095
        hi = ceiling-.56
        face.course(floor,ceiling,[(.86,2.44,lo+.76,hi,.51,2,GLASS[1]),
                                   (3.0,4.18,lo,hi,.70,0,GREEN),
                                   (5.59,face.w-.77,lo+.91,hi-.11,.33,2,GLASS[3])])
        face.ac(4.85,lo+1.41)
        face.balcony(.32,face.w-.29,lo,vary(WHITE,.80),.91,False,on_piers=True)
        face.railing(.36,face.w-.33,.85,lo+.83)
        face.awning(.15,face.w-.15,ceiling-.24,1.33,(.431,.476,.449))
        return
    wide = style=="green"
    pier = .33 if wide else 1.34
    a,b = (.31,face.w-pier) if seed%2 else (pier,face.w-.31)
    lo = floor+.095
    hi = ceiling-.46
    inset = .93 if wide else .68+.076*(seed%3)
    face.course(floor,ceiling,[(a,b,lo,hi,inset,max(2,round((b-a)/1.9)),GLASS[seed%4])])
    colour = GREEN if wide else WHITE
    reach = .52 if wide else (.51+.068*(seed%3))
    face.balcony(a,b,lo,colour,reach,False)
    if wide:
        face.railing(a+.055,b-.055,reach-.06,lo+.83)
        for x in np.linspace(a,b,4)[1:-1]:
            face.mesh.box(face.plan(x,-.105),face.u,.154,.21,lo,hi-lo,face.wall,28,top=False)
        face.awning(a-.09,b+.09,hi+.188,reach+.22,GREEN)
    if not wide and face.w>4.35 and seed%5:
        face.ac(face.w-.705 if seed%2 else .705,lo+.86+.102*(seed%4))


def rooftop(mesh, poly, rim, finish):
    """Keep the coping on the original outline. The deck sits below the parapet."""
    inside = poly.buffer(-.16,join_style="mitre")
    deck = rim-.39
    mesh.roof(inside,deck,vary(finish,.595))
    mesh.roof(poly.difference(inside),rim,vary(finish,.86),31)
    q = np.asarray(sh.orient_polygons(inside).exterior.coords)
    for a,b in zip(q,q[1:]):
        mesh.wall(a,b,deck,rim,front(unit(b-a)),vary(finish,.71),28)
    return deck


def roof_plant(mesh, face, poly, deck, high, x, setback):
    """Two enclosed cooling cabinets with independent, outward-facing grilles."""
    for dx,drop in ((0.,0.),(1.04,.14)):
        q = rectangle(face.plan(x+dx,-setback),face.u,.88,.72)
        if not poly.buffer(-.17).contains(sh.Polygon(q)):
            raise ValueError("Roof plant outside measured envelope")
        for j,n in ((0,-face.n),(1,face.u),(3,-face.u)):
            mesh.wall(q[j],q[(j+1)%4],deck,high-drop,n,STEEL,1)
        Face(mesh,q[3],q[2],deck,WHITE).panel(0.,.88,deck,high-drop,(.524,.541,.517),32)
        mesh.patch(xyz(q,high-drop),UP,WHITE,1)


def landing(mesh, face, poly, deck, roof):
    """1D's two lower levels and set-back stair room share the surveyed height."""
    roof_plant(mesh,face,poly,deck,roof-.76,.88,2.31)
    centre = face.plan(face.w*.57,-4.82)
    q = rectangle(centre,face.u,3.85,2.94)
    if not poly.buffer(-.22).contains(sh.Polygon(q)):
        raise ValueError("Roof landing outside 1D footprint")
    for j,n in ((0,-face.n),(1,face.u),(3,-face.u)):
        mesh.wall(q[j],q[(j+1)%4],deck,roof,n,face.wall,28)
    access = Face(mesh,q[3],q[2],deck,face.wall)
    access.course(deck,roof,[(.29,1.36,deck+.058,roof-.235,.21,0,STEEL),
                             (1.72,3.46,deck+.78,roof-.36,.156,1,GLASS[1])])
    access.awning(.12,3.65,roof-.065,.61)
    access.ac(2.9,deck+.12)
    mesh.patch(xyz(q,roof),UP,vary(face.wall,.62))


def low_roof(mesh, main, deck):
    """The long, low roof seen from above on approach. Clad one end over a shallow ridge."""
    depths = (-.43,-1.91,-3.39)
    level = np.array([deck+.07,deck+.355,deck+.07])
    ends = [np.array([main.plan(x,d) for d in depths]) for x in (.55,main.w*.52)]
    for plan,n in zip(ends,(-main.u,main.u)):
        for i in (0,1):
            mesh.wall(plan[i],plan[i+1],deck,level[i:i+2],n,STEEL,1)
    for i,n in ((0,main.n),(2,-main.n)):
        mesh.wall(ends[0][i],ends[1][i],deck,level[i],n,STEEL,1)
    left,right = [xyz(q,level) for q in ends]
    for i in (0,1):
        mesh.patch([left[i],right[i],right[i+1],left[i+1]],UP,SHEET,30)


def tea_house(mesh, poly, main, shared, base, roof, bottom):
    """No. 2. The pink parapet surrounds an open terrace in front of a set-back room."""
    floor = base+(roof-base)*2/3
    # No. 1 already supplies the long common wall up to 311.4 mPD.
    neighbour = 311.4
    setback = 2.14
    strip = sh.Polygon([main.plan(x,d) for x,d in
                        ((-1,.1),(main.w+1,.1),(main.w+1,-setback),(-1,-setback))])
    upper = poly.difference(strip)
    # The measured high point includes the plant on the set-back room.
    top = roof-.52
    roof_deck = rooftop(mesh,upper,top,main.wall)
    roof_plant(mesh,main,upper,roof_deck,roof,4.36,3.29)
    # Cut the rim before clipping. Two independently clipped boundaries can
    # leave a sliver on the room wall, causing a second coplanar face.
    inside = poly.buffer(-.14,join_style="mitre")
    parapet = poly.difference(inside).intersection(strip)
    mesh.roof(inside.intersection(strip),floor,vary(main.wall,.69))
    mesh.roof(parapet,floor+.86,WHITE,1)
    main.railing(.12,main.w-.12,-.07,floor+.86)
    for shape,low,high in ((poly,bottom,floor),(parapet,floor,floor+.86),(upper,floor,top)):
        q = np.asarray(sh.orient_polygons(shape).exterior.coords)
        for a,b in zip(q,q[1:]):
            face = Face(mesh,b,a,base,main.wall)
            along = np.dot(face.n,main.n)
            if shape is parapet:
                # Skip the two ends on the room wall and the shared outside edge.
                at_room = abs(along)>.99 and abs(np.dot(face.left-main.left,main.n)+setback)<.01
                at_party_wall = (np.dot(face.n,shared.n)>.99 and
                                 abs(np.dot(face.left-shared.left,shared.n))<.01)
                if not at_room and not at_party_wall:
                    face.panel(0.,face.w,low,high,PINK,31)
            elif np.dot(face.n,shared.n)>.99:
                if high>neighbour:
                    windows(face,neighbour,neighbour,top,1,358)
            elif along<.99:
                face.panel(0.,face.w,low,high,main.wall)
            elif shape is poly:
                windows(face,low,base,high,2,358,entry=True)
            else:
                w = face.w
                face.course(floor,top,[(.53,1.95,floor+.86,roof_deck-.38,.16,1,GLASS[1]),
                                        (2.36,3.56,floor+.09,roof_deck-.28,.26,0,STEEL),
                                        (4.15,w-.64,floor+.91,roof_deck-.38,.19,1,GLASS[0])])
                face.awning(2.17,3.76,roof_deck-.12,.63)
                face.ac(w-1.21,floor+.18)
                mesh.post(face.plan(.22,.047),floor,top-floor-.09,.076,STEEL,1,4,cap=True)


def build(mesh, key, poly, base, roof, kind, bottom, road):
    """Handle only the measured houses below. Leave all other geometry to villages."""
    if kind!="T" or (key not in ROW and key not in VILLAGE) or base is None or roof is None:
        return False
    q = np.asarray(poly.exterior.coords)
    row = key in ROW
    if row:
        seed,first,last = ROW[key]
        direction = (-.18,.98)
        side = (1,.18) if first else (-1,-.18) if last else None
        tiles = (0,4,1,0,2,1,0,4)[(seed-1)%8]
        style = "row"
    else:
        seed = int(key[-3:])
        direction,side,floors,tiles,style = VILLAGE[key]
    wall = TILES[tiles]
    faces = [Face(mesh,b,a,base,wall) for a,b in zip(q,q[1:])]
    main = max(faces,key=lambda f:np.dot(f.n,direction))
    other = max(faces,key=lambda f:np.dot(f.n,side)) if side else None
    if style=="pink":
        tea_house(mesh,poly,main,other,base,roof,bottom)
        return True
    rim = roof-2.12 if style=="landing" else roof
    deck = rooftop(mesh,poly,rim,wall)
    if style=="landing":
        landing(mesh,main,poly,deck,roof)
    elif key=="1100000451":
        low_roof(mesh,main,deck)
    for face in faces:
        if face is main:
            continue
        if row and face is other:
            if seed==1:
                first_return(face,bottom,base,rim)
            else:
                row_end(face,bottom,base,rim,seed)
        elif face is other or (key=="1100000360" and np.dot(face.n,other.n)<-.98):
            windows(face,bottom,base,rim,floors,seed,sills=style=="landing")
            if style in ("landing","green","eaves"):
                face.awning(.17,face.w-.17,rim-.23,.51,GREEN if style=="green" else SHEET)
        elif key=="1100000378" and np.dot(face.n,(-.95,-.30))>.98:
            # The adjoining lower building shelters the first two storeys.
            windows(face,bottom,base+(rim-base)*2/3,rim,1,seed)
        elif not (row and not first and face.n[0]>.85):
            # One copy of each party wall in the continuous row.
            face.panel(0.,face.w,bottom,rim,wall)
    if row:
        row_front(main,bottom,base,rim,seed,other)
    elif style in ("landing","loggia","green"):
        floor = base+(rim-base)*(floors-1)/floors
        windows(main,bottom,base,floor,floors-1,seed,entry=True,sills=style=="landing")
        gallery(main,floor,rim,seed,style)
    else:
        windows(main,bottom,base,rim,floors,seed,entry=style=="eaves",sills=style=="sills")
        if style=="eaves":
            main.awning(.22,main.w-.22,rim-.235,.72)
        if main.w>3.4:
            x = main.w*(.84 if key=="1100000354" else .58)
            main.ac(x,rim-(rim-base)/floors+.078)
    if style in ("eaves","landing") or row and seed%3!=2:
        x = main.w-.13 if key=="1100000354" else .13
        mesh.post(main.plan(x,.047),bottom,rim-bottom-.09,.076,STEEL,1,4,cap=True)
    return True
