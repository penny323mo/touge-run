"""Measured Tsuen Wan tower envelopes, in game XZ and metres above HKPD.

Only these iB1000 building IDs get a replacement. Recesses, corner radii,
shoulder levels and finishes are estimates from the R41 reference views.
"""
import numpy as np
import shapely as sh

from geo import unit, xyz
from model import front, rectangle, v3, vary


NAN_FUNG = "1100004623"
GOVERNMENT = "1100004483"
# Luk Yeung Sun Chuen F, G, L, M. Tsuen Kam Centre 1, 2. Discovery Park 9–12.
ESTATES = {
    "1100004653":25, "1100004697":25, "1100004735":25, "1100004813":25,
    "1100004533":26, "1100004584":26,
    "1100004191":27, "1100004250":27, "1100004289":27, "1100004348":27,
}
# Outer walls, returns and the shaded backs of service wells.
PLASTER = {
    25:((.855,.845,.805),(.692,.636,.583),(.514,.453,.413)),
    26:((.790,.758,.696),(.698,.659,.613),(.570,.383,.328)),
    27:((.853,.741,.661),(.780,.597,.517),(.589,.421,.360)),
}
GLASS = (.284,.381,.429)
STONE = (.797,.689,.605)
ROOF = (.477,.488,.473)


def _edges(q):
    return zip(q,np.roll(q,-1,axis=0))


def _road_side(a,b):
    # All race stations are on the north side of these long elevations.
    # On a CCW XZ ring, a positive X run faces north. Keep complete back
    # walls, without inferring extra slots or rebates on the unseen side.
    return b[0]>a[0]


def _recess(a,b,width,depth,splay=0.):
    axis = unit(b-a)
    left,right = (a+b)*.5-axis*(width*.5),(a+b)*.5+axis*(width*.5)
    inward = front(axis)*depth
    return left,left+inward+axis*splay,right+inward-axis*splay,right


def _luk_yeung(q):
    """Restore the two measured 1.15 m end bays lost to district simplification."""
    outline = []
    for i,(b,c) in enumerate(_edges(q)):
        a = q[i-1]
        span = np.linalg.norm(c-a)
        axis = unit(c-a)
        run = np.dot(b-a,axis)
        offset = b-a-run*axis
        inset = min(run,span-run)
        # Each end spans 13 m. One corner of its projecting bay survives,
        # enough to reconstruct both 2.65 m shoulders in the surveyed frame.
        if (abs(span-13.)<.12 and abs(inset-2.65)<.12 and
                abs(np.linalg.norm(offset)-1.15)<.12):
            left,right = a+axis*inset,c-axis*inset
            outline.extend((left,left+offset,right+offset,right))
        else:
            outline.append(b)
        if _road_side(b,c) and abs(np.linalg.norm(c-b)-8.60)<.05:
            outline.extend(_recess(b,c,2.72,.43))
    return np.array(outline)


class _Tower:
    def __init__(self,mesh,base,roof,bottom):
        self.mesh,self.base,self.roof,self.bottom = mesh,base,roof,bottom

    def tint(self,y):
        return .71 + .27*np.clip((y-self.base)/(self.roof-self.base),0,1)

    def wall(self,a,b,low,high,rgb,material,u=0.):
        # Mesh.wall stores offsets from the low edge. Keep V at zero on the
        # surveyed platform even on buried walls and across stepped setbacks.
        shade = self.tint(np.array([low,high]))
        self.mesh.wall(a,b,low,high,-front(unit(b-a)),rgb,material,
                       shade=shade,uv0=(u,low-self.base))

    def wrap(self,q,low,high,rgb,material):
        u = 0.
        for a,b in _edges(q):
            self.wall(a,b,low,high,rgb,material,u)
            u += np.linalg.norm(b-a)

    def housing(self,q,code):
        if code==25:
            q = _luk_yeung(q)
        self.mesh.roof(sh.Polygon(q),self.roof,ROOF)
        edge = np.roll(q,-1,axis=0)-q
        # Both ends of a service well turn inward. Keep its back darker than
        # the projecting flats, with solid blade edges on short returns.
        previous = np.roll(edge,1,axis=0)
        inward = previous[:,0]*edge[:,1] < previous[:,1]*edge[:,0]
        outer,side,well = PLASTER[code]
        for i,(a,b) in enumerate(_edges(q)):
            width = np.linalg.norm(b-a)
            left,right = inward[i],inward[(i+1)%len(q)]
            material = code
            if left and right:
                rgb = well
                if width<2.5:
                    material = 0
            elif width<1.92:
                rgb,material = (outer if width>1. else well),0
            else:
                rgb = side if left or right else outer
            self.wall(a,b,self.bottom,self.roof,rgb,material)

    def nan_fung(self,poly,q):
        # Retain the whole measured plinth. The rounded glass rises inside it,
        # with a shallow splayed joint halfway across the visible elevation.
        plinth = self.base+6.4
        self.wrap(q,self.bottom,plinth,(.391,.414,.414),1)
        core = poly.buffer(-3.50,join_style="mitre")
        rounded = sh.orient_polygons(core.buffer(3.12,quad_segs=3))
        glass = []
        returns = set()
        for a,b in _edges(sh.get_coordinates(rounded)[:-1]):
            glass.append(a)
            if _road_side(a,b) and np.linalg.norm(b-a)>75.:
                returns.update((len(glass),len(glass)+2))
                glass.extend(_recess(a,b,11.2,1.62,1.28))
        upper = sh.Polygon(glass)
        self.mesh.roof(poly.difference(upper),plinth,ROOF)
        # Dark glass at the two splayed returns. Keep the curtain wall's
        # mullion spacing continuous as it folds around the joint.
        u = 0.
        for j,(a,b) in enumerate(_edges(np.array(glass))):
            tint = vary(GLASS,.31) if j in returns else GLASS
            self.wall(a,b,plinth,self.roof,tint,22,u)
            u += np.linalg.norm(b-a)
        self.mesh.roof(upper,self.roof,ROOF)

    def joint(self,a,b,ledge,top,at_start=False,rgb=STONE,material=23):
        """Split only the vertical edge where an adjoining face changes level."""
        q = np.array([a,b,b,a,a if at_start else b])
        y = np.array([self.bottom,self.bottom,top,top,ledge])
        uv = np.column_stack([np.linalg.norm(q-a,axis=1),y-self.base])
        normal = v3(-front(unit(b-a)))
        for face in ([0,1,4],[1,2,3,4] if at_start else [0,4,2,3]):
            self.mesh.patch(xyz(q[face],y[face]),normal,rgb,material,uv[face],self.tint(y[face]))

    def government(self,q):
        # In plan, the two long elevations are flanked by two pairs of
        # staggered wings. Lift each surveyed return only to its own shoulder.
        height = self.roof-self.base
        outer,middle,main,cap = self.base+height*np.array([.465,.74,.906,.976])
        low = self.bottom
        core = []
        for half in (q,np.roll(q,-10,axis=0)):
            # a–b faces the street or the rear. The wing roofs are bounded
            # by c–k (inner return) and e–h (outer return) at this end.
            a,b,c,d,e,f,g,h,j,k,end = half[:11]
            if _road_side(a,b):
                left,in_left,in_right,right = _recess(a,b,8.75,.68)
                core.extend((a,left,in_left,in_right,right,b,c,k))
                self.wall(a,left,low,main,STONE,23)
                self.wall(right,b,low,main,STONE,23)
                # A final storey of small stone-framed windows above the glass.
                lintel = main-4.
                reveal = vary(STONE,.75)
                self.joint(left,in_left,lintel,main,rgb=reveal,material=0)
                self.joint(in_right,right,lintel,main,at_start=True,rgb=reveal,material=0)
                self.wall(in_left,in_right,low,lintel,GLASS,24)
                self.wall(in_left,in_right,lintel,main,STONE,23)
            else:
                core.extend((a,b,c,k))
                self.wall(a,b,low,main,STONE,23)
            # Only the exposed portions of the dividing walls rise above
            # each shoulder. No hidden internal boxes or coplanar deck lids.
            self.joint(b,c,middle,main)
            self.joint(k,end,middle,main,at_start=True)
            self.wall(c,k,middle,main,STONE,23)
            for start,end in ((c,d),(j,k)):
                self.wall(start,end,low,middle,STONE,23)
            self.joint(d,e,outer,middle)
            self.joint(h,j,outer,middle,at_start=True)
            self.wall(e,h,outer,middle,STONE,23)
            for start,end in ((e,f),(f,g),(g,h)):
                self.wall(start,end,low,outer,STONE,23)
            self.mesh.roof(sh.Polygon([e,f,g,h]),outer,ROOF)
            self.mesh.roof(sh.Polygon([c,d,e,h,j,k]),middle,ROOF)

        # Six slim windows sit between two dark stone uprights. Keep the
        # cap just inside their faces to meet the shoulders cleanly.
        centre = np.mean(q[[0,1,10,11]],axis=0)
        axis = unit(q[1]-q[0])
        lower = rectangle(centre,axis,23.8,21.2)
        upper = rectangle(centre,axis,20.4,20.9)
        basalt = (.355,.34,.331)
        lantern = []
        for index,(a,b) in enumerate(_edges(lower)):
            lantern.append(a)
            if index%2 or not _road_side(a,b):
                self.wall(a,b,main,cap,STONE,0)
                continue
            direction = unit(b-a)
            mid = (a+b)*.5
            outside,inside = mid-direction*10.2,mid-direction*8.1
            lantern.extend((outside,inside))
            self.wall(a,outside,main,cap,STONE,0)
            self.wall(outside,inside,main,cap,basalt,0)
            start = inside
            for x in (-6.25,-3.75,-1.25,1.25,3.75,6.25):
                left,right = (a+b)*.5+direction*(x-.61),(a+b)*.5+direction*(x+.61)
                lantern.extend((left,right))
                self.wall(start,left,main,cap,STONE,0)
                self.wall(left,right,main,cap,(.091,.12,.154),1)
                start = right
            inside,outside = mid+direction*8.1,mid+direction*10.2
            lantern.extend((inside,outside))
            self.wall(start,inside,main,cap,STONE,0)
            self.wall(inside,outside,main,cap,basalt,0)
            self.wall(outside,b,main,cap,STONE,0)
        self.mesh.roof(sh.Polygon(core,[lantern]),main,ROOF)
        self.mesh.roof(sh.Polygon(lantern,[upper]),cap,ROOF)
        self.wrap(upper,cap,self.roof,basalt,0)
        self.mesh.roof(sh.Polygon(upper),self.roof,ROOF)


def build(mesh,key,poly,base,roof,kind,bottom):
    """Emit one registered tower, or leave the caller's mesh untouched."""
    if kind!="T" or (key not in ESTATES and key not in (NAN_FUNG,GOVERNMENT)):
        return False
    if (None in (base,roof,bottom) or not np.isfinite([base,roof,bottom]).all() or
            roof-base<70 or bottom>base or poly.geom_type!="Polygon" or
            poly.is_empty or not poly.is_valid or poly.interiors):
        return False
    q = sh.get_coordinates(sh.orient_polygons(poly))[:-1]
    tower = _Tower(mesh,base,roof,bottom)
    if key in ESTATES:
        tower.housing(q,ESTATES[key])
    elif key==NAN_FUNG:
        if len(q)!=4 or poly.minimum_clearance<20.:
            return False
        tower.nan_fung(poly,q)
    else:
        # An updated survey could split or re-order the two wings. Refuse
        # unrecognised shapes instead of treating arbitrary points as corners.
        lengths = np.linalg.norm(np.roll(q,-1,axis=0)-q,axis=1)
        start = np.argmax(lengths)
        expected = [26.7,2.3,4.8,2.4,5.,16.4,5.,2.4,4.8,2.3]*2
        if len(q)!=20 or not np.allclose(np.roll(lengths,-start),expected,atol=.6):
            return False
        tower.government(np.roll(q,-start,axis=0))
    return True
