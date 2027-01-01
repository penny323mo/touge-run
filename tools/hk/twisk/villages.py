"""Route Twisk's opening skyline, small houses, open sheds and village shopfronts."""
from collections import defaultdict
from xml.etree import ElementTree as ET
from zipfile import ZipFile

import numpy as np
import shapely as sh

from geo import local, rows, unit
from model import Mesh, front, point, screen_right, v3, vary
import terraces
import towers


PLASTER = np.array([[.83,.79,.69],[.74,.78,.72],[.79,.73,.67],[.65,.72,.72],
                    [.82,.76,.61],[.72,.67,.59],[.72,.77,.66],[.80,.81,.79]])
TIN = np.array([[.30,.52,.56],[.51,.58,.53],[.59,.33,.24],[.22,.39,.43],
                [.48,.57,.61],[.42,.49,.44],[.55,.57,.55]])
METAL = np.array([.29,.335,.33])
SILL = np.array([.74,.735,.68])


def footprints(study, road):
    """Join clipped survey fragments first. Add a lower detail ring from the same sheets."""
    items = defaultdict(list)
    for row in rows(study/"survey/buildings.csv"):
        poly = sh.transform(sh.from_wkt(row["wkt_2326"]), local)
        key = row["buildingid"]
        base = float(row["base_mPD"]) if row["base_mPD"] else None
        roof = float(row["roof_mPD"]) if row["roof_mPD"] else None
        items[key].append((poly,row["kind"],base,roof))
    near = set(items)
    # The south-facing town below Kwong Pan Tin must read as a district.
    # Towers use official T/P heights. Low roofs extend the clusters in Chuen Lung.
    sheets = ("7-SW-16A","6-SE-20B","6-SE-15D","6-SE-15B","6-SE-15A","6-SE-10A",
              "6-SE-10B","6-NE-15C","6-NE-20A","6-NE-20D")
    for name in sheets:
        with ZipFile(study/"ib1000"/(name+".zip")) as archive:
            layer = next(n for n in archive.namelist() if n.endswith("/Building.gml"))
            doc = ET.fromstring(archive.read(layer))
        for member in doc.findall("{*}featureMember"):
            props = {e.tag.split("}")[-1]:e.text for e in member[0] if not len(e)}
            key = props["BUILDINGID"]
            kind = props.get("TYPEOFBUILDINGBLOCK")
            if (key in near or kind not in ("T","P") or props.get("BUILDINGSTATUS") != "E" or
                    not props.get("ROOFLEVEL") or not props.get("BASELEVEL")):
                continue
            base,roof = float(props["BASELEVEL"]),float(props["ROOFLEVEL"])
            if roof-base<2.5:
                continue
            for part in member[0].findall(".//{*}PolygonPatch"):
                lines = part.find("{*}exterior").findall(".//{*}posList")
                points = np.vstack([np.fromstring(q.text,sep=" ").reshape(-1,3)[:,[1,0]] for q in lines])
                poly = sh.Polygon(local(points))
                if not poly.is_valid:
                    poly = sh.make_valid(poly)
                if poly.area > 18:
                    items[key].append((poly,kind,base,roof))
    for key in sorted(items):
        parts = items[key]
        _,kind,base,roof = parts[0]
        merged = sh.union_all([q[0] for q in parts])
        dist = merged.distance(road.line)
        if key not in near:
            reach = 685 if roof-base>18 else 82
            if merged.distance(sh.Point(road.xy[-1]))<345:
                reach = 345
            if dist>reach:
                continue
        yield key,kind,base,roof,merged,key in near


def inset_frame(mesh, centre, axis, width, low, height, rgb, material):
    """One unbroken pane. Its UV spans the frame as well as the glass or vent."""
    p,q = centre-axis*(width*.5),centre+axis*(width*.5)
    mesh.patch([point(p,low),point(q,low),point(q,low+height),point(p,low+height)],
               v3(front(axis)),rgb,material,uv=[(0,0),(1,0),(1,1),(0,1)])


def street_face(mesh, a, b, normal, base, roof, wall, rng, shutter, hero):
    """A shaded, recessed pair of casements, sill, pressed-metal doors and canopies."""
    span = np.linalg.norm(b-a)
    height = roof-base
    axis = screen_right(normal)
    centre = (a+b)*.5
    floors = max(1,min(4,round(height/3.25)))
    level = height/floors
    bays = min(5,max(1,int(span/2.75)))
    spacing = span/bays
    door = int(rng.integers(bays))
    windows = terraces.GLASS
    canopy = TIN[int(rng.integers(len(TIN)))]
    for storey in range(floors):
        floor = base + storey*level
        for j in range(bays):
            at = centre + axis*((j+.5-bays/2)*spacing)
            width = min(1.62,spacing*.68)
            if storey==0 and (j==door or shutter):
                width = min(spacing*.84,2.75 if shutter else 1.18)
                mesh.panel(at+normal*.018,axis,width+.15,floor+.05,min(2.34,level*.85),METAL,1)
                mesh.panel(at+normal*.031,axis,width,floor+.08,min(2.2,level*.78),
                           vary(canopy,.78) if shutter else [.39,.345,.282],9 if shutter else 0)
                if hero:
                    mesh.panel(at+normal*.045,axis,width*.78,floor+level*.59,.23,[.19,.26,.28],2)
                continue
            pane = windows[int(rng.integers(len(windows)))]
            h = min(1.52,level*.45)
            low = floor + level*.32
            # Keep the original per-window draw for the tint. Preserve the
            # location of adjacent AC boxes and awnings in the same building.
            tint = rng.choice([.91,1.,1.02,.87,1.09])
            inset_frame(mesh,at+normal*.035,axis,width+.17,low-.085,h+.17,vary(pane,tint),29)
            if hero:
                mesh.box(at+normal*.115,axis,width+.32,.28,low-.12,.09,SILL,0)
                if rng.random()<.34 and width>.8:
                    unit_at = at+axis*width*.24+normal*.24
                    mesh.box(unit_at,axis,.63,.48,low-.56,.43,[.72,.72,.672],1,bottom=True)
                    inset_frame(mesh,unit_at+normal*.248,axis,.5,low-.50,.31,[.58,.61,.57],32)
    if shutter or (hero and rng.random()<.7):
        y = base+min(2.46,level*.87)
        u = axis*(span*.48)
        inner,outer = centre+normal*.07,centre+normal*.84
        vertices = [point(inner-u,y+.22),point(inner+u,y+.22),point(outer+u,y),point(outer-u,y)]
        mesh.patch(vertices,[0,1,0],canopy,1)
        mesh.patch(np.array(vertices)-[0.,.047,0.],[0,-1,0],vary(canopy,.56),1)
        mesh.panel(outer,axis,span*.96,y-.15,.15,vary(canopy,1.13),1)
        if hero:
            for k in (-.45,.45):
                anchor = centre + axis*span*k
                mesh.beam(point(anchor+normal*.09,y-.32),point(anchor+normal*.82,y-.06),.03,METAL,1,4)
    if hero and floors>1:
        # A narrow projecting balcony with horizontal rails, behind the road envelope.
        width = min(span*.62,5.35)
        centre = centre+normal*.39
        mesh.box(centre,axis,width,.8,base+level-.13,.16,vary(wall,.9),bottom=True)
        for v in (.44,.88):
            mesh.box(centre+normal*.36,axis,width,.052,base+level+v,.057,METAL,1)
        for t in np.linspace(-.48,.48,5):
            mesh.post(centre+normal*.36+axis*t*width,base+level,.93,.035,METAL,1,4)


def add_house(mesh, poly, base, roof, kind, ground, road, close, rng, key):
    q = np.asarray(poly.exterior.coords)[:-1]
    grades = ground.sample(q)
    centre = np.array(poly.representative_point().coords[0])
    station,offset = road.closest(centre)
    road_at = road.frame(station).xz
    distance = sh.Point(centre).distance(road.line)
    street = close and distance<=40
    hero = street and (distance<=21 or 4330<=station<=4550)
    if base is None or roof is None:
        base = float(np.median(grades))
        roof = base + rng.uniform(2.45,3.85)
    if roof-base < .35:
        return False
    bottom = min(base-.15,float(np.min(grades))-.28)
    if (towers.build(mesh,key,poly,base,roof,kind,bottom) or
            terraces.build(mesh,key,poly,base,roof,kind,bottom,road)):
        return True
    high = roof-base>12.5 or kind=="P"
    plaster = PLASTER[rng.integers(len(PLASTER))]
    metal = TIN[rng.integers(len(TIN))]
    wall = np.minimum(1,plaster*1.14) if high else plaster
    if kind=="TS":
        wall = metal*.48 + plaster*.52
    if not close:
        wall = wall*.83 + [.068,.073,.07]
    # Lightly sloping sheet roof on temporary/open structures only.
    axis = unit(q[1]-q[0])
    pitch = float(rng.uniform(.055,.14)) if kind in ("TS","OS") else 0.
    slope = front(axis)*pitch
    projection = q@slope
    peak = np.max(projection)
    def roof_y(points):
        return roof - np.minimum(1.,peak-points@slope)
    mesh.roof(poly,roof_y,metal if pitch else vary(plaster,.78),1 if pitch else 0)
    directions = []
    sides = []
    v = rng.uniform(0,12)
    for ring in (poly.exterior,*poly.interiors):
        ring_points = np.asarray(ring.coords)
        for a,b in zip(ring_points,ring_points[1:]):
            edge = b-a
            width = np.linalg.norm(edge)
            if width<.005:
                continue
            normal = -front(edge/width)
            top = roof_y(np.array([a,b]))
            if kind=="OS":
                mesh.wall(a,b,top-.21,top,normal,metal,1)
                if width>.65:
                    mesh.post(a,bottom,top[0]-bottom,.09,METAL,1,4)
                continue
            material = (8 if kind=="T" else 6) if high or not close else 9 if kind=="TS" else 0
            mesh.wall(a,b,bottom,top,normal,wall,material,shade=(.62,.98),uv0=(v,bottom-base))
            if close and width>1:
                mesh.wall(a+normal*.021,b+normal*.021,top-.19,top,normal,
                          metal if pitch else vary(plaster,.83),1 if pitch else 0)
            if not high and width>2 and roof-base>2:
                dot = np.dot(unit(road_at-(a+b)*.5),normal)
                if dot>(-.09 if hero else .08):
                    directions.append(dot*min(width,8))
                    sides.append((a,b,normal))
            v += width
    if kind=="OS":
        mesh.roof(poly,lambda x:roof_y(x)-.21,vary(metal,.58),1,underside=True)
        return True
    if high and close:
        # Tower faces use the game facade repeat. Local roof decks are offset from the core.
        radius = min(4.,poly.boundary.distance(sh.Point(centre))*.6)
        if radius>.75:
            mesh.box(centre,axis,radius*1.8,radius*1.25,roof,1.3,vary(plaster,.74),9)
    elif street and sides:
        for face in np.argsort(-np.array(directions))[:2 if hero else 1]:
            a,b,normal = sides[face]
            # A low roof alone does not locate a shop.
            street_face(mesh,a,b,normal,base,roof,wall,rng,kind=="TS",hero)
    return True


def villages(study, road, sites, ground):
    mesh = Mesh()
    stats = defaultdict(int)
    # Clearance includes the balcony, AC box, lean-to eave and all window trim.
    protected = road.corridor(1.85)
    sh.prepare(protected)
    for key,kind,base,roof,merged,close in footprints(study,road):
        stats["survey_ids" if close else "background_candidates"] += 1
        if sh.intersects(protected, merged):
            merged = merged.difference(protected)
            stats["trimmed_for_course"] += 1
        rng = np.random.default_rng(int(key))
        tolerance = .14 if close else 1.12
        merged = sh.orient_polygons(merged.simplify(tolerance))
        made = False
        for poly in sh.get_parts(merged):
            if poly.geom_type!="Polygon" or poly.area < (1. if close else 12.):
                continue
            mesh.section = "near_"+kind if close else "district"
            if add_house(mesh,poly,base,roof,kind,ground,road,close,rng,key):
                made = True
                sites.clear.append(poly.buffer(.65))
        if made:
            stats["near_ids" if close else "background_ids"] += 1
            if close and base is not None and roof is not None:
                stats["paired_heights"] += 1
    stats["triangles_by_type"] = dict(mesh.counts)
    return mesh,dict(stats)
