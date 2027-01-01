"""Off-course Salisbury Road paint and concrete kerbs in the TRK-16 terrain.
Original data © HKSAR Government, CSDI Portal and relevant organisations.
See data/README.md. All dimensions are metres in local world coordinates.
"""
import numpy as np
import shapely as sh
from shapely.ops import substring

from streets import UP, features, unit

# Transport Planning and Design Manual, vol. 3, section 5.4.2.
# Each pair is (paint, gap). Phase starts at the surveyed feature origin.
LINES = {'RM1101':(1.,5.), 'RM1104':(4.,2.), 'RM1107':(1.,1.), 'RM1109':None}


def _window(t, start, end):
    s = np.r_[start,t.td[(t.td>start)&(t.td<end)],end]
    near = t.at(s)[:,[0,2]]
    far = t.at(s,37.)[:,[0,2]]
    return sh.Polygon(np.vstack((near,far[::-1]))).buffer(0)


def _strokes(line, pattern, allowed):
    # Clip after measuring the original arc, including portions hidden by a
    # junction or ramp. A clipping boundary must never reset the dash phase.
    if pattern is None:
        runs = [line]
    else:
        ink,gap = pattern
        runs = (substring(line,d,d+ink) for d in np.arange(0.,line.length,ink+gap))
    for run in runs:
        for part in sh.get_parts(run.intersection(allowed)):
            if part.length>.12:
                yield part.buffer(.05,cap_style='flat',join_style='mitre')


def _deck(vertices, bounds):
    # Use the same float32 positions as the saved terrain, but do all plane
    # calculations in double precision. Keep the index local to Salisbury Rd.
    deck = vertices.reshape(-1,3,3)
    xz = deck[:,:,[0,2]]
    near = ((xz.max(1)>=bounds[0]) & (xz.min(1)<=bounds[1])).all(1)
    deck = deck[near].astype('f4').astype(float)
    return deck,sh.polygons(sh.linearrings(deck[:,:,[0,2]]))


def _height(triangles, xz):
    a,p,q = triangles.transpose(1,0,2)
    n = np.cross(p-a,q-a)
    slope = -n[:,[0,2]]/n[:,1,None]
    return a[:,1,None]+((xz-a[:,None,[0,2]])*slope[:,None,:]).sum(2)


def _drape(b, ink):
    # Intersect the paint footprint with the actual triangulated asphalt.
    # A single line may cross several terrain cells or a crest. Recomputing
    # heights from the smooth road profile would miss the grade within a cell.
    vertices,_,_,colour = b.arrays[0]
    assert np.all(colour[:,3]==5), 'Expected the asphalt batch before road paint'
    deck,road = _deck(vertices,np.array(ink.bounds).reshape(2,2))
    strips = sh.get_parts(ink)
    i,j = sh.STRtree(road).query(strips,predicate='intersects')
    parts = sh.intersection(strips[i],road[j])
    tris,k = sh.get_parts(sh.constrained_delaunay_triangles(parts),return_index=True)
    # Preserve the deck plane at every vertex after float32 XZ rounding.
    xy = sh.get_coordinates(tris).reshape(-1,4,2)[:,:3].astype('f4').astype(float)
    y = _height(deck[j[k]],xy)
    b.faces(np.stack((xy[:,:,0],y+.018,xy[:,:,1]),axis=2),'e8e7dc',8,UP)


def _paint(b, markings, allowed):
    # Lateral tolerance for the two independent maps, plus half a line.
    safe = allowed.buffer(-.095)
    sh.prepare(safe)
    ink = []
    for p,obj in markings:
        code = p.get('LINETYPE')
        if code not in LINES or p.get('level') not in (None,0) or not safe.intersects(obj):
            continue
        for line in sh.get_parts(obj):
            ink.extend(_strokes(line,LINES[code],safe))
    if ink:
        _drape(b,sh.union_all(ink))


def _facing(t, edge):
    # The clockwise asphalt boundary has its exterior on the left. Keep
    # only lengths facing the driving carriageway, skipping island returns.
    xy = sh.get_coordinates(edge.simplify(.023))
    middle = (xy[:-1]+xy[1:])*.5
    distance = sh.line_locate_point(t.fwd,sh.points(middle))
    centre = sh.get_coordinates(sh.line_interpolate_point(t.fwd,distance))
    normal = unit(np.diff(xy,axis=0))[:,::-1]*[-1.,1.]
    side = (normal*unit(centre-middle)).sum(1)>.5
    for i,j in np.flatnonzero(np.diff(np.r_[False,side,False])).reshape(-1,2):
        run = sh.LineString(xy[i:j+1])
        if run.length>2.:
            yield sh.get_coordinates(run.segmentize(2.))


def _kerbs(t, b, runs):
    if not runs:
        return
    # Seat the kerb on the as-built triangles, including the paving on
    # the median side. The profile supplies a datum at uncovered joints.
    xz = np.vstack(runs)
    y = t.paving_height(xz)
    points = sh.points(xz)
    for vertices,_,_,colour in b.arrays[:4]:
        if colour[0,3] not in (5,3,1,0):
            continue
        deck,ground = _deck(vertices,(xz.min(0),xz.max(0)))
        i,j = sh.STRtree(ground).query(points,predicate='intersects')
        y[i] = _height(deck[j],xz[i,None,:])[:,0]
    for xy,base in zip(runs,np.split(y,np.cumsum([len(p) for p in runs[:-1]]))):
        _kerb(b,xy,base)


def _kerb(b, xy, base):
    # Estimated 160 mm precast section. The buried skirt closes the seam
    # against the median paving. Equal offsets at corners use mitred joins.
    direction = unit(np.diff(xy,axis=0))
    outward = direction[:,::-1]*[-1.,1.]
    m = unit(outward[:-1]+outward[1:])
    m /= (m*outward[1:]).sum(1,keepdims=True)
    offset = np.vstack((outward[0],m,outward[-1]))
    profile = np.array([[.012,-.08],[.012,.10],[.037,.125],
                        [.147,.125],[.172,.10],[.172,-.08]])
    xz = xy[None,:,:]+profile[:,0,None,None]*offset[None,:,:]
    row = np.stack((xz[:,:,0],base[None,:]+profile[:,1,None],xz[:,:,1]),axis=2)
    for i,tint in enumerate(('88877f','c9c7bc','b4b3aa','c9c7bc','88877f')):
        b.strip(row[i],row[i+1],tint,9)
    for i,n in [(0,-direction[0]),(-1,direction[-1])]:
        cap = row[[0,1,2, 0,2,3, 0,3,4, 0,4,5],i]
        b.faces(cap,'94938a',9,[n[0],0.,n[1]])


def furnish(t,b):
    """Append only surveyed counterpart lines (8) and median kerbs (9)."""
    # Highways Department pavement polygons on opposite sides of the
    # median. The divided Hung Hom Bypass approaches are separate features.
    roads = {p['uid']:g for p,g in features(t.src/'pavement_hyd.geojson')
             if p['level']==0 and p['type']==1 and g.is_valid}
    own = sh.union_all([roads[k] for k in ('PG55713I','PG12889E0913','PG12890E0913')])
    other = sh.union_all([roads[k] for k in ('PG55715I','PG12865E0913')])
    other = sh.orient_polygons(other,exterior_cw=True)
    # Before the flyover separates, both routes share a road polygon.
    bypass = sh.union_all([g for p,g in features(t.src/'roads_td.geojson')
                           if p.get('street')=='紅磡繞道'])
    window = _window(t,0.,123.).union(_window(t,475.,890.))
    markings = [(p,g) for p,g in features(t.src/'markings.geojson') if window.intersects(g)]
    junctions = sh.union_all([g.convex_hull for p,g in markings
                              if p['class'] in ('crossing','yellow_box_line','yellow_box_area')])
    # clearance includes the closed seam, both approaches and the bore.
    # The terrain audit expands the racing surface by .75 m. Add room
    # for the mitred kerb and for changes of width across station samples.
    protect = sh.union_all([t.clearance(1.07),bypass.buffer(7.),junctions.buffer(.32)])
    use = window.difference(protect)
    _paint(b,markings,other.intersection(use))
    # Follow a pair of measured, separated asphalt boundaries. Stop at
    # junctions and where the course barrier takes up the median.
    gap = own.buffer(9.).difference(own.buffer(.28)).intersection(use.buffer(-.21))
    edge = sh.line_merge(other.boundary.intersection(gap),directed=True)
    runs = [run for line in sh.get_parts(edge) if line.length>2. for run in _facing(t,line)]
    _kerbs(t,b,runs)
