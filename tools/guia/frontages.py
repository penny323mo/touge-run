"""Recover selected trackside footprints that fail the blanket road exclusion.

Run from the project root with the same Geofabrik extract as compile.py.
Produce an ODbL data file, independent of the hand-built elevations.
"""
import hashlib
import json
import math
import sys
from pathlib import Path

import osmium
from pyproj import Transformer
from shapely.geometry import LineString, Polygon
from shapely.geometry.polygon import orient

# Exclude the museum, the post tower and the three wings of Seaview Garden.
# Their other footprints are already handled by the district builder.
RIDGE = {734442882, 1258927031, 1258927032, 1258927033, 1258927034, 1258927035, 330083074}
SENG_VO = 205784482
EXTRA = {SENG_VO, 347053215, 347053229, 1309653197, 1309653198, 1309653199, 693559554,
         1309653200, 1309653201, 330666097, 330666100, 693559553}
ESTIMATED = {734442882: 6.3, 693559553: 5.3}
PBF_SHA = '7b575c9d8d4b4f9d40a99b6e68c4f5bd89f06cf3ec69317525fd8128e08a25f7'


def frontage(road, edge, path, raw, wid):
    """Move only the nearest vertices and keep their original order.

    Allow room for a pedestrian pavement, crash barrier and shallow bays.
    Measure clearance against both continuous road edges after rounding,
    including the inside of a corner between individual centre samples.
    """
    polygon = orient(Polygon(raw), 1).simplify(.17)
    points = list(polygon.exterior.coords)[:-1]
    mid = round(path.project(polygon.centroid) * len(road) / path.length)
    nearby = road[mid-28:mid+29]
    setbacks = []
    for x, z in points:
        a, _, b, width, t, _ = min(nearby, key=lambda p: (p[0]-x)**2+(p[2]-z)**2)
        lateral = (x-a)*math.cos(t)-(z-b)*math.sin(t)
        side = math.copysign(1, lateral)
        setbacks.append((side*math.cos(t), -side*math.sin(t), abs(lateral)-width))
    # Keep collinear joints between adjacent residential plots continuous.
    for step in range(61):
        margin = 2.48 + step*.05
        ring = [[round(p[0]+dx*max(0, margin-gap), 2), round(p[1]+dz*max(0, margin-gap), 2)]
                for p, (dx, dz, gap) in zip(points, setbacks)]
        shape = Polygon(ring)
        if shape.is_valid and shape.exterior.is_ccw and shape.distance(edge) >= 2.46:
            break
    else:
        raise ValueError(f"Unresolved road conflict on {wid}")
    if shape.area < polygon.area*.48 or shape.hausdorff_distance(polygon)>7.3:
        raise ValueError(f"Excessive setback on {wid}")
    return ring, mid, round(shape.distance(edge), 3), round(shape.hausdorff_distance(polygon), 2)


def extract(pbf):
    if hashlib.sha256(pbf.read_bytes()).hexdigest()!=PBF_SHA:
        raise ValueError("Unexpected Macau extract")
    meta = json.loads(Path("web/guia.json").read_text())
    project = Transformer.from_crs(4326, meta["projection"], always_xy=True)
    c, s = meta["rotation"]
    road = meta['samples']
    path = LineString([(x,z) for x,_,z,*_ in road]+[(road[0][0],road[0][2])])
    def kerb(direction):
        return Polygon([(x+direction*w*math.cos(t),z-direction*w*math.sin(t)) for x,_,z,w,t,_ in road])
    edge = kerb(-1).symmetric_difference(kerb(1))
    selected = RIDGE | EXTRA
    assert not selected.intersection(row[0] for row in meta['lots'])
    parcels = []

    class NearRoad(osmium.SimpleHandler):
        def way(self,w):
            if w.id not in selected:
                return
            points=[]
            for node in w.nodes:
                x,y = project.transform(node.location.lon,node.location.lat)
                points.append([round(c*x+s*y,2),round(s*x-c*y,2)])
            ring, mid, gap, shift = frontage(road,edge,path,points,w.id)
            # Baguio Court has conflicting nine and eleven-storey reports.
            # Retain the raw tag separately. It has no reliable local datum.
            baguio = w.id in (1258927031, 1258927032, 1258927033)
            observed = float(w.tags['height']) if 'height' in w.tags else None
            height = 34.15 if baguio else (observed or ESTIMATED[w.id])
            parcels.append(dict(way=w.id, station=mid*2, name=w.tags.get('name:zh',''),
                                base=round(road[mid][1],2), height=height, estimated=baguio or observed is None,
                                group='ridge' if w.id in RIDGE else 'street',
                                clearance=gap, setback=shift, ring=ring))
            if w.id==SENG_VO:
                # Retain the footprint and storey count separately from
                # the shifted front wall. The right of way overlaps it.
                parcels[-1].update(osm_ring=points[:-1],levels=int(w.tags['building:levels']))
            if baguio:
                parcels[-1].update(osm_height=observed, roof=round(parcels[-1]['base']+height,2),
                                   basis='entrance plus ten residential bands, datum uncertain')
    NearRoad().apply_file(str(pbf),locations=True)
    assert {r['way'] for r in parcels} == selected
    parcels.sort(key=lambda r:r['station'])
    data = {k:meta[k] for k in ['source','attribution','licence','projection','rotation']}
    data.update(sha256=PBF_SHA, parcels=parcels)
    Path('tools/guia/frontages.json').write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')


if __name__ == '__main__':
    extract(Path(sys.argv[1]))
