"""Bus bays, solar shelters, direction-specific stop poles and timetables."""
import numpy as np

from earthworks import keyed_edge
from geo import xyz
from lettering import label
from model import UP, front, point, v3, vary


CRIMSON = np.array([.748,.125,.104])
WHITE = np.array([.922,.9,.823])
ALUMINIUM = np.array([.59,.655,.662])
TEAL = np.array([.205,.347,.358])
SEAT = np.array([.635,.353,.204])
SURFACE = np.array([.465,.478,.453])
INK = np.array([.123,.167,.184])


def bus_sign(mesh, centre, axis, floor):
    """Unbranded route disc, banded post and schedule, readable from both approaches."""
    pole = centre
    mesh.post(pole,floor-.27,2.55,.06,WHITE,1,6)
    for level in (.17,.69,1.23,1.78):
        mesh.post(pole,floor+level,.25,.0625,CRIMSON,1,6)
    mesh.post(pole,floor-.06,.18,.127,TEAL,1,8,cap=True)
    disc = point(pole,floor+2.39)
    for k in (-1,1):
        u = axis*k
        n = v3(front(u))
        at = disc+n*.045
        angles = np.arange(18)*np.pi/9
        rim = np.cos(angles[:,None])*v3(u)+np.sin(angles[:,None])*UP
        for a,b in zip(rim,np.roll(rim,-1,axis=0)):
            mesh.patch([at,at+a*.272,at+b*.272],n,WHITE,12)
            mesh.patch([at+a*.272,at+b*.272,at+b*.348,at+a*.348],n,CRIMSON,12)
            if k==1:
                mesh.patch([at+a*.348,at+b*.348,at+b*.348-n*.09,at+a*.348-n*.09],
                           a+b,CRIMSON,0)
        label(mesh,"51",pole+front(u)*.053,u,floor+2.24,.293,INK,stretch=.92,stroke=.113,mat=0)
    at = pole+front(axis)*.085
    mesh.box(at,axis,.365,.075,floor+.87,.77,TEAL,1)
    mesh.panel(at+front(axis)*.043,axis,.321,floor+.91,.68,WHITE,0)
    mesh.panel(at+front(axis)*.047,axis,.32,floor+1.48,.108,CRIMSON,0)
    for k in range(5):
        mesh.panel(at+front(axis)*.048,axis,.248,floor+.96+k*.085,.02,INK,0)


def shelter(mesh, frame, side, depth):
    centre = frame.at(side*(frame.w+depth-.94))
    n = -frame.right*side
    u = frame.forward*side
    # Face towards the road on either side.
    if np.dot(front(u), n)<0:
        u = -u
    base = frame.y-.08
    w = 4.78
    for t in (-.47,0,.47):
        anchor = centre + u*t*w - n*.64
        mesh.box(anchor,u,.11,.15,base-.49,2.94,ALUMINIUM,1)
        mesh.box(anchor,u,.16,.18,base-.53,.67,TEAL,1)
        mesh.beam(point(anchor,base+1.99),point(anchor+n*1.26,base+2.47),.069,ALUMINIUM,1,4)
    for k in (-1,1):
        # Glazed route board inset in a folded metal frame.
        at = centre+u*k*w*.23-n*.644
        mesh.box(at,u,2.12,.055,base+.83,1.47,TEAL,1)
        mesh.panel(at+n*.037,u,1.975,base+.93,1.25,[.34,.47,.49],2)
        if k==1:
            mesh.panel(at+n*.044,u,.94,base+1.06,1.01,WHITE,0)
            mesh.panel(at+n*.048,u,.94,base+1.82,.25,CRIMSON,0)
            label(mesh,"51",at+n*.056,u,base+1.85,.18,WHITE,1.23)
            for i in range(6):
                mesh.panel(at+n*.05,u,.73,base+1.12+i*.109,.027,TEAL,0)
        else:
            mesh.panel(at+n*.046,u,.8,base+.99,.62,[.47,.61,.59],2)
    # Curved pressed-metal roof, dark soffit and a fine vermilion lip.
    profile = [(-.95,2.36),(-.43,2.52),(.23,2.58),(.82,2.51),(1.03,2.42)]
    left,right = centre-u*2.57,centre+u*2.57
    for (x,lo),(z,hi) in zip(profile,profile[1:]):
        roof = [point(left+n*x,base+lo),point(right+n*x,base+lo),
                point(right+n*z,base+hi),point(left+n*z,base+hi)]
        mesh.patch(roof,UP,TEAL,1)
        mesh.patch(np.array(roof)-UP*.058,-UP,vary(ALUMINIUM,.7),1)
        for k,p in ((-1,left),(1,right)):
            a,b = point(p+n*x,base+lo),point(p+n*z,base+hi)
            mesh.patch([a,b,b-UP*.088,a-UP*.088],v3(u*k),ALUMINIUM,1)
    mesh.box(centre+n*1.015,u,5.16,.09,base+2.316,.115,CRIMSON,1,bottom=True)
    mesh.box(centre-n*.95,u,5.14,.095,base+2.26,.11,TEAL,1,bottom=True)
    for t in (-1.52,1.52):
        mesh.box(centre+u*t-n*.21,u,.13,.44,base-.56,1.02,ALUMINIUM,1)
    for t in (-1.61,-.8,0,.8,1.61):
        mesh.box(centre+u*t-n*.195,u,.75,.49,base+.43,.09,SEAT,0,bottom=True)
    mesh.box(centre-n*.445,u,4.07,.082,base+.68,.19,SEAT,0)


def bus_bays(mesh, road, sites, ground):
    mesh.section = "bus_stops"
    for stop in sites.stops:
        side = stop.side
        edge = np.linspace(-stop.length*.49,stop.length*.49,max(5,round(stop.length/2)))
        f = road.frame(stop.s+edge)
        depth = np.maximum(stop.apron(f.s),1.14)
        a = f.at(side*(f.w+.99))
        b = f.at(side*(f.w+depth))
        atop = f.y-.185
        btop = f.y-.103
        bottom = keyed_edge(ground,b,btop-.27,.11)
        inner = keyed_edge(ground,a,atop-.22,.08)
        for k,d in ((0,-1),(-1,1)):
            mesh.wall(a[k],b[k],(inner[k],bottom[k]),(atop[k],btop[k]),
                      f.forward[k]*d,vary(SURFACE,.68),10)
        for j in range(len(edge)-1):
            t = j+1
            mesh.patch([point(a[j],atop[j]),point(a[t],atop[t]),point(b[t],btop[t]),point(b[j],btop[j])],
                       UP,SURFACE if stop.bay else vary(SURFACE,1.18),0)
            mesh.wall(b[j],b[t],bottom[j:t+1],btop[j:t+1],f.right[j]*side,vary(SURFACE,.83),10)
            mesh.wall(a[j],a[t],inner[j:t+1],atop[j:t+1],-f.right[j]*side,vary(SURFACE,.71),10)
            # Short boarding kerb. Leave the inner shoulder to the race road.
            if stop.bay and abs((edge[j]+edge[t])*.5) < stop.length*.25:
                norm = side*f.right[j:t+1]
                inside = b[j:t+1]-norm*1.78
                outside = b[j:t+1]-norm*1.60
                below,above = btop[j:t+1]-.08,btop[j:t+1]+.13
                mesh.wall(*inside,below,above,-norm[0],vary(WHITE,.82),0)
                mesh.wall(*outside,below,above,norm[0],vary(WHITE,.76),0)
                mesh.patch(np.vstack([xyz(inside,above),xyz(outside,above)[::-1]]),UP,WHITE,0)
        if stop.shelter:
            shelter(mesh,road.frame(stop.s),side,stop.depth)
        # Signs face traffic on their own side. The marker stands clear of shelter roofs.
        shift = 3.38*side if stop.shelter else (-2.6 if stop.s==7404. else 0.)
        sf = road.frame(stop.s+shift)
        offset = stop.depth - (1.63 if stop.bay else 1.14 if stop.shelter else .46)
        bus_sign(mesh,sf.at(side*(sf.w+offset)),-side*sf.right,sf.y-.107)
