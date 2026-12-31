"""Nihonbashi River elevations. All heights and XZ loops come from the C1 survey.

The historic quays are seen from above their second storeys. Keep the cornices,
roof breaks, recessed decks and glazed bays legible along the elevated road.
"""
import math

import numpy as np
import shapely as sh
from shapely.affinity import scale

import finishes as mat
from stock import walls, METAL, GLASS, WARM, COOL, VENT, TILE, STONE


def ledge(mesh, plan, base, depth, run, colour, material=STONE):
    """Wrap even short corner chords in one continuous slab with a shaded soffit."""
    rim = plan.buffer(run, join_style='mitre', mitre_limit=1.55)
    mesh.solid(rim, base, base+depth, colour, material, bottom=True)


def bays(w, b, y0, y1, columns, floors, palette, kind, start=0., end=None, depth=0.):
    end = w.length if end is None else end
    uv = mat.grid(b.seed, columns, floors)
    w.face(start, end, y0, y1, depth, palette, kind, .86, uv)


def setbacks(mesh, plan, base, top, colour, material=METAL):
    """Sloped seam of a shallow copper roof. Connect corresponding eave vertices."""
    centre = plan.centroid
    peak = scale(plan, .74, .64, origin=centre)
    for a, b in zip(walls(mesh,plan), walls(mesh,peak)):
        mesh.quad((a.point(0,base), a.point(a.length,base),
                   b.point(b.length,top), b.point(0,top)), colour, material)
    mesh.cap(peak, top, colour, material)


def crown(mesh, x, z, bottom, peak, width):
    """A small copper finial set into the raised part of the roof."""
    h = peak-bottom
    for t0, t1, radius, finish in [(0.,.15,1.,'3c504d'),(.15,.71,.56,'57786b'),
                                   (.71,.80,.83,'405c55'),(.80,1.,.19,'48534f')]:
        foot = sh.Point(x,z).buffer(width*radius, quad_segs=2)
        mesh.solid(foot,bottom+t0*h,bottom+t1*h,finish,METAL)


def nomura(mesh, b):
    """Preserved west wing. Seven distinct levels behind a stepped stone base."""
    plan = b.levels[0][1][0]
    base = b.base
    attic = b.roof-7.15
    mesh.cap(plan, attic, '665c51')
    for w in walls(mesh,plan):
        width = w.length
        if width<3.6:
            w.face(0,width,base-1.7,base+4.82,0.,'a39a89',STONE,.66)
            w.face(0,width,base+4.82,attic,0.,'553932',TILE,.86)
            continue
        cols = max(1,round(width/3.12))
        # First floor colonnade, four even tiled storeys, a shallower
        # sixth-floor arcade between the two terracotta courses.
        bays(w,b,base-1.7,base+4.82,cols,1,'aaa395',mat.PIER)
        bays(w,b,base+4.82,attic-3.72,cols,4,'674239',mat.BRICK)
        bays(w,b,attic-3.72,attic,cols,1,'452f2b',mat.MASONRY)
        for i in range(cols+1):
            x = .20+i*(width-.4)/cols
            w.box(x-.19,x+.19,attic-3.8,attic,.0,.46,'82574a',TILE)
            if i%2==0:
                w.box(x-.20,x+.20,base-.35,base+4.84,.0,.37,'beb59f',STONE)
    for y, d, r in [(base+4.57,.32,.27),(attic-3.84,.24,.27),(attic-.31,.38,.62)]:
        ledge(mesh,plan,y,d,r,'9f7660' if y>base+5. else 'bcb5a8')
    # Set the light upper gallery back from the brown brickwork. Use
    # the west and north faces of the actual lot to locate the round end.
    upper = plan.buffer(-2.53).buffer(1.89,quad_segs=4).simplify(.048)
    eaves = b.roof-3.74
    for w in walls(mesh,upper):
        if w.length<2.6:
            w.face(0,w.length,attic,eaves,0.,'d9d0bd',STONE)
            continue
        bays(w,b,attic,eaves,round(w.length/3.02),1,'e5dfcf',mat.PIER)
        w.box(.02,w.length-.02,eaves-.52,eaves-.34,.0,.55,'e9e1ce',STONE)
    ledge(mesh,upper,eaves-.19,.22,.38,'765549',TILE)
    mesh.cap(upper,eaves+.05,'5a685c',METAL)
    # The pitched roof and spire only occupy the western head of the wing.
    west = sh.intersection(upper,sh.box(*upper.bounds[:2], upper.bounds[0]+16.,upper.bounds[3]))
    setbacks(mesh,west,eaves+.07,eaves+1.18,'5b8371')
    centre = west.centroid
    crown(mesh,centre.x,centre.y,eaves+1.13,b.roof,.68)
    # The glazed staircase and lift head directly behind the low west end
    # break the long roof line without raising the building's highest point.
    core = upper.buffer(-3.,join_style='mitre')
    cut = west.bounds[2]+5.6
    for i, (offset, width) in enumerate(((0.,5.6),(11.,7.85))):
        x = cut+offset
        plan = core.intersection(sh.box(x,upper.bounds[1],x+width,upper.bounds[3]))
        if plan.area<8.:
            continue
        level = b.roof-(.64 if i==0 else 1.45)
        mesh.solid(plan,eaves,level,'a6a39a',STONE)
        for w in walls(mesh,plan):
            if w.length>3.:
                w.face(.58,w.length-.58,level-1.19,level-.58,.061,'334344',VENT)
        ledge(mesh,plan,level-.18,.22,.19,'625955',METAL)


def round_head(w, x, sill, half, jamb, index):
    """Recessed warehouse windows with a round heading and a stone sill."""
    light = (GLASS,GLASS,WARM,GLASS,COOL,GLASS,GLASS)[index%7]
    w.face(x-half,x+half,sill,jamb,.085,'21323c',light)
    arc = np.linspace(0.,math.pi,7)
    p = w.point
    opening = [p(x+half*math.cos(t),jamb+half*math.sin(t),.085) for t in arc]
    mesh = w.mesh
    mesh.triangles([(p(x,jamb,.085),a,b) for a,b in zip(opening,opening[1:])],
                   '21323c',light)
    # Extrude only the visible returns. The glass is set behind a continuous
    # stone architrave. Adjacent segments share the same radial end points.
    def rim(t, radius, depth):
        return p(x+radius*math.cos(t),jamb+radius*math.sin(t),depth)
    for a,b in zip(arc,arc[1:]):
        mesh.quad((rim(a,half,.30),rim(a,half+.17,.30),
                   rim(b,half+.17,.30),rim(b,half,.30)), 'c6b493',STONE)
        mesh.quad((rim(a,half,.075),rim(a,half,.30),
                   rim(b,half,.30),rim(b,half,.075)), '746451',STONE)
        mesh.quad((rim(a,half+.17,.30),rim(a,half+.17,0.),
                   rim(b,half+.17,0.),rim(b,half+.17,.30)), 'b9a782',STONE)
    for u in (x-half-.17,x+half):
        w.box(u,u+.17,sill,jamb,.0,.30,'c6b493',STONE,top=False)
    w.box(x-half-.24,x+half+.24,sill-.17,sill,.0,.38,'ad9e85',STONE)
    w.face(x-.048,x+.048,sill,jamb,.131,'544c43',METAL)
    w.face(x-half,x+half,jamb-.067,jamb+.024,.126,'514536',METAL)


def loggia(w, x, y):
    # A small Juliet balcony on the boat-shaped corner of the warehouse.
    w.box(x-1.57,x+1.57,y-.24,y,0.,1.08,'ac997d',STONE)
    w.box(x-1.57,x+1.57,y+.88,y+1.03,.76,1.08,'c8ba9e',STONE)
    for u in np.linspace(x-1.47,x+1.47,9):
        w.box(u-.082,u+.082,y,y+.88,.82,1.03,'c9b79b',STONE,top=False)
    for u in (x-1.53,x+1.39):
        w.box(u,u+.14,y,y+1.,.0,.82,'b6a690',STONE)


def warehouse(mesh, b, plan, top):
    """Original west and river sections of the old warehouse below the tower."""
    y = b.base
    mesh.cap(plan,top,'84796a')
    for w in walls(mesh,plan):
        width = w.length
        w.face(0,width,y-1.65,y+2.65,0.,'6e6559',STONE,.68)
        if width>6.:
            bays(w,b,y+2.65,y+7.29,round(width/1.95),1,'756653',mat.CURTAIN)
        else:
            w.face(0,width,y+2.65,y+7.29,0.,'514b42',STONE)
        w.face(0,width,y+7.29,top,0.,'d3be9a',STONE,.88)
        if width<3.15:
            continue
        west = w.dz<-.94 and width>30.
        pairs=7 if west else max(1,round(width/5.08))
        for i in range(pairs):
            x=(i+.5)*width/pairs
            spacing=min(.72,width/pairs*.154)
            if west and i==pairs//2:
                for j in range(2):
                    sill=y+8.71+j*4.97
                    w.face(x-1.23,x+1.23,sill,sill+3.15,.073,'2d3842',GLASS)
                    for post in (-.66,0.,.66):
                        w.face(x+post-.044,x+post+.044,sill,sill+3.15,.12,'655846',METAL)
                    loggia(w,x,sill)
                continue
            for k in (-1,1):
                u = x+spacing*k
                for j in (0,1):
                    sill=y+9.51+j*4.97
                    glass = WARM if (i+2*j+k)%8==4 else GLASS
                    w.face(u-.46,u+.46,sill,sill+2.37,.085,'223137',glass)
                    w.face(u-.041,u+.041,sill,sill+2.37,.142,'635542',METAL)
                    w.box(u-.52,u+.52,sill-.075,sill+.079,.0,.245,'b5a184',STONE,caps=False)
                    if width>7.:
                        v = u+1.01*k
                        w.face(v-.086,v+.086,sill+1.84,sill+2.24,.062,'594d44',VENT)
        arches=11 if west else max(1,round(width/2.95))
        for i in range(arches):
            x=(i+.5)*width/arches
            if west and i==arches//2:
                round_head(w,x,top-4.79,1.09,top-3.19,i)
                loggia(w,x,top-4.79)
            else:
                round_head(w,x,top-4.14,.62,top-2.92,i)
    ledge(mesh,plan,y+7.23,.36,.43,'978564')
    ledge(mesh,plan,top-.27,.41,.32,'b4a386')


def office_strip(w, a, z, sill, head, floor, edge):
    """Alternate occupied office suites across the ribbon, not random pixels."""
    # All the small chords on a corner are part of the same curved room.
    bays = max(1, round((z-a)/2.14))
    pitch = (z-a)/bays
    for k in range(bays):
        suite = (k+floor%3)//3 if bays>1 else 0
        light = (9*floor+5*suite+3*edge)%17
        material = COOL if light in (1, 4, 11) else WARM if light==7 else GLASS
        shade = ('405868','415c6e','4b6270','395062')[(suite+floor*3+edge)%4]
        u = a+k*pitch
        w.face(u,u+pitch,sill,head,0.,shade,material)
        if k:
            w.face(u-.059,u+.059,sill,head,.082,'878984',METAL)
    if z-a>3.9:
        w.box(a,z,sill-.11,sill+.024,0.,.11,'a7a495',METAL,caps=False)


def dia(mesh, b):
    """The stepped riverside warehouse and the rounded, banded office tower."""
    (base, (quay,)), (shoulder, (tower,)), (top, (attic,)) = b.levels
    warehouse(mesh,b,quay,base)
    start = base+4.10
    # A plant floor at the seismic break separates the two scales. The
    # reinstated bridge wheelhouse sits on the roof of the west warehouse.
    foot = tower.buffer(-.62,join_style='mitre')
    mesh.solid(foot,base,start-.14,'354149',VENT)
    ledge(mesh,tower,start-.38,.43,.23,'827865',METAL)
    west = min(walls(mesh,tower),key=lambda w:w.xz(w.length*.5)[0] if w.length>12 else np.inf)
    nose = sh.Point(*west.xz(west.length*.81,4.96))
    # Only the part anchored on the old structure can carry the wheelhouse.
    if quay.covers(nose.buffer(2.65)):
        for a,h,r,col,tag in [(.0,2.5,1.9,'bbaa88',STONE),(2.5,.32,2.54,'716354',METAL),
                              (2.82,1.47,2.2,'2d4450',GLASS),(4.29,.32,2.54,'bead8d',STONE),
                              (4.61,1.18,1.3,'ad9d7c',STONE),(5.79,.21,1.47,'63574b',METAL)]:
            mesh.solid(nose.buffer(r,quad_segs=3),base+a,base+a+h,col,tag)
    count=11
    rise=(shoulder-start)/count
    # The central stack of curtain glazing is continuous across the
    # stone bands on the west end. Do not tile the bends with tiny rooms.
    for edge, w in enumerate(walls(mesh,tower)):
        width=w.length
        central=w.dz<-.92 and width>20.
        spans=[(0.,width)]
        if central:
            u,v=.245*width,.755*width
            spans=[(0.,u),(v,width)]
            bays(w,b,start,shoulder,8,count,'415668',mat.CURTAIN,u,v)
            for x in np.linspace(u,v,9):
                w.box(x-.058,x+.058,start,shoulder,0.,.24,'485158',METAL,caps=False)
        for i in range(count):
            lo=start+i*rise
            hi=start+(i+1)*rise
            for a,z in spans:
                sill=lo+rise*.426
                w.face(a,z,lo,sill,0.,'c8bba7',STONE,.83)
                # Keep neighbouring chords at the east end in one lighting group.
                group = min(edge, 7)+(1 if a else 0)
                office_strip(w,a,z,sill,hi-.36,i,group)
                w.face(a,z,hi-.36,hi,0.,'625c53',METAL)
            if central:
                w.box(u,v,lo+.04,lo+.44,.02,.29,'555351',METAL,caps=False)
    mesh.cap(tower,shoulder,'786e62')
    ledge(mesh,tower,shoulder-.31,.44,.29,'82745d',METAL)
    for w in walls(mesh,attic):
        if w.length>4.:
            bays(w,b,shoulder,shoulder+3.52,max(1,round(w.length/3.3)),1,'cabb9e',mat.MASONRY)
        else:
            w.face(0,w.length,shoulder,shoulder+3.52,0.,'cabb9e',STONE)
        w.face(0,w.length,shoulder+3.52,top,0.,'a59e89',STONE,.78)
    ledge(mesh,attic,shoulder+3.52,.28,.26,'655b4b',METAL)
    ledge(mesh,attic,top-.30,.30,.26,'665c51',METAL)


def tokiwabashi(mesh, b):
    """The thin ends read as a rounded fin above the river, with a dark plinth."""
    (shoulder, (plate,)), (top, (crown,)) = b.levels
    # Survey models encode the blunt end in three straight chords. Retain
    # the notch and the two service corners, rolling only the outer bends.
    tower = plate.buffer(-1.76,join_style='mitre').buffer(1.76,quad_segs=4).simplify(.07)
    podium = b.base+22.85
    mezzanine = b.base+11.1
    for w in walls(mesh,tower):
        width=w.length
        cols=max(1,round(width/1.64))
        bays(w,b,b.base-1.6,mezzanine,cols,2,'223f44',mat.CURTAIN)
        bays(w,b,mezzanine,podium,cols,2,'313b41',mat.CURTAIN)
        if width>9.:
            for x in np.linspace(.54,width-.54,max(2,round(width/5.4))):
                w.box(x-.22,x+.22,b.base-.7,mezzanine,0.,.61,'535a58',METAL)
        # Keep glazing continuous in the horizontal flights between darker
        # slab edges. Give the two lobby storeys a different bay pitch.
        if width<1.05:
            w.face(0,width,podium,shoulder,0.,'385362',GLASS)
        else:
            bays(w,b,podium,shoulder,cols,33,'536773',mat.CURTAIN)
        if width>9.:
            count=round(width/6.18)
            for x in np.arange(1,count)*width/count:
                w.box(x-.06,x+.06,podium,shoulder,0.,.28,'495353',METAL,caps=False)
    for height in (mezzanine,podium):
        ledge(mesh,tower,height-.44,.59,1.1,'635f51',METAL)
    # Return each outer rib to the glazing on both lips. A single face
    # appeared detached when seen edge-on from the previous curve.
    for edge in walls(mesh,tower):
        if edge.dx<-.74 or edge.dz<-.85:
            continue
        for y in np.linspace(podium,shoulder,34)[1:]:
            edge.box(0,edge.length,y-.71,y-.21,0.,.22,'364650',METAL,caps=False)
    mesh.cap(tower,shoulder,'485359',METAL)
    for w in walls(mesh,crown):
        w.face(0,w.length,shoulder,top,0.,'41484b',VENT)
    ledge(mesh,crown,top-.32,.32,.34,'616d73',METAL)


def copper_roofs(mesh, b):
    """Resolve the old bank's segmented hipped roofs inside the measured lot."""
    eave, halls = b.levels[1]
    high = sh.union_all(b.levels[2][1])
    old = sh.union_all(halls).difference(high)
    for plan in sh.get_parts(old):
        if plan.area<240:
            continue
        # A single uniform resize would cross the surrounding courtyards.
        # Inset each wing separately, keeping dormers clear of office towers.
        inner = plan.buffer(-3.54, join_style='mitre').simplify(.075)
        if inner.is_empty:
            continue
        apron = plan.difference(inner)
        tri = sh.get_parts(sh.constrained_delaunay_triangles(apron))
        xz = sh.get_coordinates(tri).reshape(-1,4,2)[:,:3]
        units = sh.distance(sh.points(xz), plan.boundary)
        xyz = np.empty((len(tri),3,3))
        xyz[:,:,(0,2)] = xz
        xyz[:,:,1] = eave+.065+np.minimum(units/3.54,1.)*1.98
        flip = np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0])[:,1]>0.
        xyz[flip] = xyz[flip,::-1]
        mesh.triangles(xyz,'578776',METAL)
        mesh.cap(inner,eave+2.045,'607f71',METAL)
