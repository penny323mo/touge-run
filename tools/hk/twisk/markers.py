"""Characteristic roadside objects. Sizes and colours are original approximations."""
import numpy as np
import shapely as sh

from geo import unit
from lettering import label
from model import UP, front, point, rectangle, screen_right, v3, vary
from pavilions import BRONZE, IVORY, STEEL, STONE, TIMBER
from stops import INK, WHITE


JASPER = np.array([.161,.374,.278])
RED = np.array([.716,.171,.106])


def yuen_long(mesh, road, ground):
    mesh.section = "yuen_long"
    f = road.frame(6332.)
    centre = f.at(-f.w-3.12)
    u = unit(f.right*.83+f.forward*.56)
    n = front(u)
    level = f.y-.11
    for side in (-1,1):
        p = centre+side*u*1.29
        foot = min(ground.sample(p)-.38,level-.48)
        mesh.box(p,u,.39,.44,foot,level-foot+.20,STONE,10)
        mesh.post(p,level+.2,2.12,.136,RED,11,10)
        mesh.post(p,level+.23,.12,.159,vary(RED,.82),11,10)
        mesh.box(p,u,.34,.36,level+2.03,.23,RED,11,bottom=True)
        mesh.box(p,u,.48,.44,level+2.23,.115,BRONZE,1,bottom=True)
    mesh.box(centre,u,2.49,.15,level+.60,1.45,RED,0,bottom=True)
    for side in (-1,1):
        axis,d = u*side,n*side
        mesh.panel(centre+d*.081,axis,2.27,level+.69,1.29,[.947,.926,.822],0)
        label(mesh,"元朗",centre+d*.094,axis,level+1.088,.738,[.24,.215,.177],1.10,stroke=.077,mat=0)
        label(mesh,"YUEN LONG",centre+d*.094,axis,level+.777,.231,[.19,.32,.255],1.18,stroke=.115,mat=0)
    mesh.box(centre,u,3.14,.66,level+2.212,.13,RED,0,bottom=True)
    for x in np.linspace(-1.46,1.46,11):
        mesh.box(centre+u*x,u,.117,.86,level+2.289,.124,vary(RED,.83),0,bottom=True)
    # Glazed green barrel tiles rise towards both ends of the ridge.
    def ridge(x,t):
        up = .205*abs(x/1.77)**4
        return point(centre+u*x+n*t,level+2.39+up+(.62-abs(t))**1.35*.86)
    for a,b in zip(np.linspace(-1.77,1.77,21)[:-1],np.linspace(-1.77,1.77,21)[1:]):
        for side in (-1,1):
            for t,v in ((.62,.33),(.33,0.)):
                p = [ridge(a,t*side),ridge(b,t*side),ridge(b,v*side),ridge(a,v*side)]
                mesh.patch(p,UP,JASPER,11)
                mesh.patch(np.array(p)-UP*.075,-UP,vary(TIMBER,.80),0)
                mesh.beam(p[0]+UP*.018,p[3]+UP*.018,.034,vary(JASPER,1.31),11,5)
                if t==.62:
                    mesh.patch([p[0]-.103*UP,p[1]-.103*UP,p[1],p[0]],v3(n)*side,
                               vary(JASPER,1.1),11)
        mesh.beam(ridge(a,0.),ridge(b,0.),.085,vary(JASPER,1.12),11,6)
    for side in (-1,1):
        a = ridge(side*1.77,0.)
        mesh.beam(a,a+UP*.19+v3(u)*side*.09,.088,JASPER,11,6,end_radius=.049,cap=True)
    # A short run of low steel rails behind the district marker.
    f = road.frame(np.arange(6335.,6350.,2.3))
    q = f.at(-f.w-2.16)
    heights = ground.sample(q)
    for p,y in zip(q,heights):
        mesh.post(p,y-.14,1.14,.039,STEEL,1,5)
    for j in range(len(q)-1):
        for h in (.36,.92):
            mesh.beam(point(q[j],heights[j]+h),point(q[j+1],heights[j+1]+h),.023,STEEL,1,4)


def tai_mo_shan(mesh, road, ground, sites):
    mesh.section = "mountain_junction"
    f = road.frame(6208.5)
    # The public garden is shortened on the race side to preserve the sightline and guardrail.
    island = sites.island.difference(road.corridor(1.16))
    coords = sh.get_coordinates(island.simplify(.15).segmentize(1.4))
    base = ground.sample(coords)
    for j in range(len(coords)-1):
        a,b = coords[j:j+2]
        h,k = base[j:j+2]
        u = unit(b-a)
        start,end = front(u)*.069, -front(u)*.069
        mesh.patch([point(a+start,h+.147),point(b+start,k+.147),point(b+end,k+.147),point(a+end,h+.147)],
                   UP,IVORY,0)
        for v in (start,end):
            mesh.wall(a+v,b+v,(h-.24,k-.24),(h+.147,k+.147),unit(v),STONE,10)
    centre = np.array(sites.island.centroid.coords[0]) + f.right*.30
    u = unit(f.right*.79-f.forward*.61)
    n = front(u)
    level = ground.sample(centre)+.23
    for side in (-1,1):
        p = centre+side*u*1.13
        floor = ground.sample(p)-.35
        mesh.post(p,floor,level+2.00-floor,.104,TIMBER,0,8,end_radius=.091,cap=True)
        mesh.post(p,floor,.60,.173,STONE,10,8,cap=True)
    for j in range(4):
        mesh.box(centre,u,3.01,.175,level+.779+.272*j,.261,vary(TIMBER,1.02+.036*j),0,bottom=True)
    for side in (-1,1):
        d,axis = n*side,u*side
        label(mesh,"大帽山道",centre+d*.098-axis*.198,axis,level+1.18,.567,WHITE,stretch=.986)
        label(mesh,"TAI MO SHAN",centre+d*.098-axis*.198,axis,level+.89,.209,WHITE,stretch=1.34)
        p = centre+u*1.19+d*.098
        mesh.panel(p,axis,.385,level+1.262,.067,WHITE,12)
        for k in (-1,1):
            mesh.patch([point(p+u*.065,level+1.296),point(p-u*.006,level+1.296+.175*k),
                        point(p+u*.22,level+1.296)],v3(d),WHITE,12)
    # A country-park gate lies across the side road only, well away from the racing line.
    branch = sites.spurs[-1][0]
    p = np.array(branch.interpolate(17.).coords[0])
    direction = unit(np.array(branch.interpolate(19.).coords[0])-np.array(branch.interpolate(15.).coords[0]))
    u = front(direction)
    y = ground.sample(p)
    for k in (-1,1):
        foot = p+u*2.47*k
        bottom = min(ground.sample(foot)-.35,y-.22)
        mesh.box(foot,u,.24,.24,bottom,y+1.22-bottom,WHITE,0)
        mesh.box(foot,u,.25,.25,y+.77,.29,RED,12)
    for k in range(10):
        mesh.box(p+u*(k-4.5)*.49,u,.49,.125,y+.93,.15,RED if k%2 else WHITE,12,bottom=True)
    # M156 is a small waymarker, not a highway kilometre stone.
    f = road.frame(6334.4)
    p = f.at(-f.w-1.42)
    y = ground.sample(p)
    mesh.box(p,f.right,.20,.20,y-.18,1.26,STONE,10)
    mesh.box(p,f.right,.211,.207,y+.851,.227,WHITE,0)
    label(mesh,"M156",p-f.forward*.111,f.right,y+.924,.064,INK,.90,mat=0)


def chuen_lung(mesh, road, ground):
    mesh.section = "chuen_lung"
    # A deep green cast-metal roadside postbox, with no copied insignia.
    f = road.frame(4475.5)
    p = f.at(f.w+2.03)
    u = unit(f.right*.63-f.forward*.78)
    n = front(u)
    y = ground.sample(p)
    colour = np.array([.092,.337,.235])
    mesh.post(p,y-.09,.24,.345,vary(colour,.61),1,12,cap=True)
    mesh.post(p,y+.14,1.16,.306,colour,1,14)
    mesh.post(p,y+1.29,.077,.359,vary(colour,.87),1,14,cap=True)
    mesh.post(p,y+1.367,.104,.321,vary(colour,1.19),1,14,end_radius=.188,cap=True)
    mesh.box(p+n*.296,u,.414,.16,y+.938,.256,vary(colour,.87),1,bottom=True)
    mesh.panel(p+n*.38,u,.334,y+1.015,.082,INK,0)
    mesh.panel(p+n*.32,u,.331,y+.512,.30,IVORY,0)
    label(mesh,"238",p+n*.329,u,y+.592,.124,INK,1.,stroke=.105,mat=0)
    # Hand-painted tea-village sign by the residential cluster, a fictional shopfront.
    f = road.frame(4505.4)
    p = f.at(f.w+1.63)
    axis = unit(f.right*.60-f.forward*.80)
    n = front(axis)
    y = ground.sample(p)
    mesh.post(p,y-.27,3.72,.079,TIMBER,0,8)
    mesh.box(p,axis,.867,.165,y+1.17,2.32,JASPER,11,bottom=True)
    for sign in (-1,1):
        mesh.panel(p+sign*n*.089,axis*sign,.754,y+1.24,2.18,IVORY,0)
        for j,ch in enumerate("川龍茶"):
            label(mesh,ch,p+sign*n*.099,axis*sign,y+2.775-j*.69,.562,
                  RED if j==2 else INK,stroke=.071,mat=0)
    mesh.box(p,axis,1.02,.40,y+3.46,.098,TIMBER,0,bottom=True)


def trail(mesh, ground, a, b):
    """Grade the short flights along their actual heading, then set the timber rails."""
    mesh.section = "trail_steps"
    axis = screen_right(unit(b-a))
    y0,y1 = ground.sample(np.array([a,b]))
    length = np.linalg.norm(b-a)
    steps = max(4,int(np.ceil((y1-y0)/.193)),int(np.ceil(length/.66)))
    rise = (y1-y0)/steps
    depth = length/steps
    if rise<=0:
        raise ValueError("Trail must run uphill")
    prev = {}
    for j in range(steps):
        p = a+(b-a)*(j+.5)/steps
        level = y0+(j+1)*rise+.066
        corners = rectangle(p,axis,1.36,depth)
        floor = min(ground.sample(corners).min()-.22,level-.24)
        mesh.box(p,axis,1.36,depth+.018,floor,level-floor,STONE,10)
        if j%3==0 or j==steps-1:
            for k in (-1,1):
                centre = p+axis*k*.59
                top = point(centre,level+1.)
                mesh.post(centre,level-.2,1.2,.049,TIMBER,0,6)
                if k in prev:
                    mesh.beam(prev[k],top,.053,TIMBER,0,6)
                prev[k] = top


def village_gates(mesh, road, ground):
    mesh.section = "shek_kong"
    for station,side,offset,span in ((9524,-1,10.,5.8),(9534,1,10.2,5.4),(9541,1,14.2,3.8)):
        f = road.frame(station)
        p = f.at(side*offset)
        u = f.forward
        top = ground.sample(p)+1.76
        for k in (-1,1):
            foot = p+u*k*span*.5
            y = min(ground.sample(foot)-.4,top-1.65)
            mesh.box(foot,u,.374,.41,y,top-y,STONE,10)
            mesh.box(foot,u,.456,.472,top-.01,.143,IVORY,0)
        for t in (.21,1.34):
            mesh.box(p,u,span-.27,.077,top-t,.078,vary(JASPER,.83),1)
        for j in np.linspace(-span*.48,span*.48,20):
            mesh.box(p+u*j,u,.056,.064,top-1.43,1.34,JASPER,1)
        for k in (-1,1):
            mesh.beam(point(p,top-1.32),point(p+u*span*.46*k,top-.21),.043,vary(JASPER,.81),1,4)


def junctions(mesh, road, ground, sites):
    yuen_long(mesh,road,ground)
    tai_mo_shan(mesh,road,ground,sites)
    chuen_lung(mesh,road,ground)
    for a,b in sites.works.flights.values():
        trail(mesh,ground,a,b)
    village_gates(mesh,road,ground)
