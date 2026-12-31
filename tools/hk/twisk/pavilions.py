"""Open polygonal pavilions with swept tiled eaves and a traditionally lettered plaque."""
from xml.etree import ElementTree as ET
from zipfile import ZipFile

import numpy as np
import shapely as sh

from geo import local, rows, unit
from lettering import label
from model import UP, front, point, screen_right, vary


IVORY = np.array([.85,.835,.758])
GREEN = np.array([.212,.36,.318])
BRONZE = np.array([.61,.48,.26])
TIMBER = np.array([.317,.204,.149])
STONE = np.array([.615,.589,.531])
STEEL = np.array([.667,.693,.683])


def pavilion_plans(study):
    for r in rows(study/"survey/landmarks.csv"):
        if r["code"]!="PAV":
            continue
        with ZipFile(study/"ib1000"/(r["sheet"]+".zip")) as z:
            layer = next(n for n in z.namelist() if n.endswith("/BuiltStructurePolygon.gml"))
            doc = ET.fromstring(z.read(layer))
        for member in doc.findall("{*}featureMember"):
            record = member[0]
            if record.findtext("{*}BUILTSTRUCTUREPOLYGONID")!=r["feature_id"]:
                continue
            coords = np.vstack([np.fromstring(e.text,sep=" ").reshape(-1,3)[:,[1,0]]
                                for e in record.findall(".//{*}posList")])
            poly = sh.orient_polygons(sh.Polygon(local(coords)).simplify(.05))
            yield float(r["centre_s_m"]),np.asarray(poly.exterior.coords)[:-1]
            break
        else:
            raise ValueError("Missing iB1000 pavilion identifier")


def slab(mesh, centre, ring, base, top, scale, colour):
    plan = centre + (ring-centre)*scale
    for a,b in zip(plan,np.roll(plan,-1,axis=0)):
        mesh.wall(a,b,base,top,-front(unit(b-a)),colour,10)
    mesh.roof(sh.Polygon(plan),top,vary(colour,1.08),10)


def curved_roof(mesh, plan, centre, height, rise, hero):
    """Four or six hips. The outer corners turn up and cast a deep shadow under the soffit."""
    split = 10 if hero else 6
    for a,b in zip(plan,np.roll(plan,-1,axis=0)):
        n = -front(unit(b-a))
        def at(t, radius, lift):
            cornice = ((2*t-1)**4)*(.36 if hero else .26)*radius**3
            xy = centre+((a-centre)*(1-t)+(b-centre)*t)*(radius+cornice*.085)
            return point(xy,height+rise*lift+cornice)
        rings = [(1.055,.00),(.85,.072),(.61,.213),(.34,.53),(.065,1.)]
        ridge = [at(0,*row) for row in rings]
        for t in range(split):
            left,right = t/split,(t+1)/split
            for j, (outer,inner) in enumerate(zip(rings,rings[1:])):
                u,v,w,x = at(left,*outer),at(right,*outer),at(right,*inner),at(left,*inner)
                tile = vary(GREEN,.83+.044*j+.042*(t%2))
                mesh.patch([u,v,w,x],UP,tile,11)
                if j==0:
                    mesh.patch([u-.146*UP,v-.146*UP,v,u],np.array([n[0],0,n[1]]),
                               vary(GREEN,.84),11)
                    mesh.patch([u-.145*UP,v-.145*UP,point(centre,height-.12)],-UP,
                               vary(TIMBER,.78),0)
                if hero:
                    # Raised seams and shallow bands pick up highlights as the player turns.
                    mesh.patch([u+.018*UP,v+.018*UP,v*.93+w*.07+.018*UP,u*.93+x*.07+.018*UP],
                               UP,vary(GREEN,1.20),11)
                    mesh.patch([u+.022*UP,u*.87+v*.13+.022*UP,x*.87+w*.13+.022*UP,x+.022*UP],
                               UP,vary(GREEN,1.13),11)
        for u,v in zip(ridge,ridge[1:]):
            mesh.beam(u+UP*.06,v+UP*.06,.085,vary(GREEN,1.19),11,6)
        tip = unit(a-centre)
        mesh.beam(ridge[0],point(ridge[0][[0,2]]+tip*.20,ridge[0][1]+.29),
                  .106,GREEN,11,6,end_radius=.039,cap=True)
    top = height+rise
    mesh.post(centre,top-.135,.225,.32,GREEN,11,10,end_radius=.20,cap=True)
    mesh.post(centre,top+.09,.16,.18,BRONZE,1,8,end_radius=.098,cap=True)
    mesh.post(centre,top+.24,.24,.12,GREEN,11,8,end_radius=.018,cap=True)


def pavilions(mesh, study, road, ground):
    info = []
    for s,plan in pavilion_plans(study):
        hero = abs(s-7414)<2
        mesh.section = "hero_pavilion" if hero else "other_pavilions"
        centre = np.mean(plan,axis=0)
        f = road.frame(s)
        facing = unit(f.xz-centre)
        grade = ground.sample(centre)
        floor = grade+.30
        eaves = floor+2.78 if hero else floor+2.58
        slab(mesh,centre,plan,min(grade,ground.sample(plan).min())-.42,grade+.145,1.015,STONE)
        slab(mesh,centre,plan,grade+.13,floor,.934,vary(STONE,1.06))
        posts = centre + (plan-centre)*.736
        colours = IVORY if hero else np.array([.721,.70,.617])
        for xy in posts:
            mesh.post(xy,floor,.25,.225,vary(STONE,.82),10,8,cap=True)
            mesh.post(xy,floor+.25,eaves-floor-.47,.152,colours,11,10)
            mesh.post(xy,eaves-.34,.19,.20,IVORY,11,8,end_radius=.27,cap=True)
        fronts = []
        for j,(a,b) in enumerate(zip(posts,np.roll(posts,-1,axis=0))):
            span = np.linalg.norm(b-a)
            u = unit(b-a)
            normal = -front(u)
            midpoint = (a+b)*.5
            fronts.append(np.dot(normal,facing))
            mesh.box(midpoint,u,span+.40,.31,eaves-.35,.27,vary(TIMBER,1.07),bottom=True)
            mesh.box(midpoint,u,span+.28,.33,eaves-.205,.047,BRONZE,1)
            for k in (-1,1):
                pt = midpoint+u*k*(span*.5-.095)
                mesh.beam(point(pt,eaves-.79),point(pt-u*k*.53,eaves-.28),.075,TIMBER,0,4)
            if np.dot(normal,facing)<.3:
                mesh.box(midpoint,u,span-.12,.38,floor+.42,.112,vary(TIMBER,1.23),bottom=True)
                for side in (-1,1):
                    mesh.box(midpoint+u*side*span*.30,u,.18,.28,floor,.43,STONE,10)
        curved_roof(mesh,plan,centre,eaves,1.52 if hero else 1.27,hero)
        if hero:
            j = int(np.argmax(fronts))
            a,b = posts[j],posts[(j+1)%len(posts)]
            normal = -front(unit(b-a))
            axis = screen_right(normal)
            centre_board = (a+b)*.5+normal*.235
            mesh.box(centre_board,axis,1.86,.13,eaves-.65,.53,BRONZE,1,bottom=True)
            mesh.panel(centre_board+normal*.071,axis,1.78,eaves-.613,.454,[.12,.19,.163],0)
            label(mesh,"英雄亭",centre_board+normal*.084,axis,eaves-.575,.377,[.974,.843,.533],1.09)
            # Two flights of silver rail with an opening, clear of the boarding bay.
            for side in (-1,1):
                anchor = centre + normal*3.56 + axis*side*2.12
                for k in np.linspace(-1.2,1.2,7):
                    pt = anchor+axis*k
                    mesh.post(pt,ground.sample(pt)-.10,
                              max(.25,grade+1.07-ground.sample(pt)),.034,STEEL,1,5)
                for h in (.41,.935):
                    mesh.beam(point(anchor-axis*1.2,grade+h),point(anchor+axis*1.2,grade+h),
                              .045,STEEL,1,6,cap=True)
        info.append({"s":s, "sides":len(plan), "floor":round(float(floor),3),
                     "centre":[round(float(v),3) for v in centre]})
    return info
