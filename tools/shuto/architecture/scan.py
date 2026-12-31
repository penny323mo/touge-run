"""Extract footprint and roof plans from pinned PLATEAU CityGML 2.0 XML.

Target the published Tokyo 2025 schema and spelling. The reader checks
member counts and does not load images or follow external references.
"""
from pathlib import Path
import argparse
import collections
import gzip
import json
import mmap
import re

import numpy as np
import shapely as sh

from source import local, ORIGIN

POS = re.compile(rb'<gml:posList>([^<]*)</gml:posList>')
POLY = re.compile(rb'<gml:Polygon[ >].*?</gml:Polygon>',re.S)
NEW = re.compile(rb'<bldg:Building gml:id="bldg_([^"]+)">')
NAME = re.compile(rb'<gml:name>([^<]*)</gml:name>')
HEIGHT = re.compile(rb'<bldg:measuredHeight uom="m">([^<]*)')
USE = re.compile(rb'<bldg:usage[^>]*>([^<]*)')
FLOORS = re.compile(rb'<bldg:storeysAboveGround>([^<]*)')
ROOF = re.compile(rb'<bldg:RoofSurface[ >].*?</bldg:RoofSurface>',re.S)


def first(pattern, data, default=""):
    m = pattern.search(data)
    return m[1].decode() if m else default


def polygons(fragment):
    return [POS.findall(p) for p in POLY.findall(fragment)]


def unpack(faces):
    """One projection per building. Preserve courtyards and roof tiers."""
    rings = [np.fromstring(p,sep=' ').reshape(-1,3) for face in faces for p in face]
    a = np.concatenate(rings)
    pts = np.round(local(a[:,0],a[:,1]),3)
    h, result = [], []
    start = k = 0
    for face in faces:
        shape = []
        heights = rings[k][:,2]
        h.append([float(np.min(heights)),float(np.median(heights)),float(np.max(heights))])
        for ring in face:
            stop = start+len(rings[k])
            shape.append(pts[start:stop].tolist())
            k += 1
            start = stop
        result.append(shape)
    return result,h


def block(poly):
    return sh.Polygon(poly[0],poly[1:])


def road(path):
    points = np.loadtxt(path,delimiter=',',skiprows=1)
    xz = (points[:,1:3]-ORIGIN)*[1.,-1.]
    seg = sh.linestrings(np.stack((xz[:-1],xz[1:]),axis=1))
    return points,xz,seg,sh.STRtree(seg)


def records(file, route, counts):
    points,xz,seg,tree = route
    with file.open('rb') as f, mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ) as page:
        start = 0
        while True:
            start = page.find(b'<bldg:Building ',start)
            if start<0:
                return
            end = page.find(b'</bldg:Building>',start)
            if end<0:
                raise ValueError(f'Unclosed building {file.name}')
            chunk = page[start:end]
            start = end+1
            counts['read'] += 1
            marker = NEW.match(chunk)
            if not marker:
                raise ValueError(f'Unknown building ID in {file.name}')
            pos = chunk.find(b'<bldg:lod1Solid>')
            if pos<0:
                counts['no_lod1']+=1
                continue
            header = chunk[:pos]
            use = int(first(USE,header,'0'))
            h = float(first(HEIGHT,header,'0'))
            floors = int(first(FLOORS,header,'0'))
            # The first LOD1 ring is the floor of the solid.
            first_ring = POS.search(chunk,pos)
            y_lod1 = np.fromstring(first_ring[1],sep=' ').reshape(-1,3)[:,2]
            if np.ptp(y_lod1)>.005:
                counts['nonplanar_lod1_floor']+=1
            base = float(np.min(y_lod1))
            plan = polygons(header[header.find(b'<bldg:lod0RoofEdge>'):])
            if not plan:
                counts['ground_from_lod1']+=1
                plan = [[first_ring[1]]]
            outlines,_ = unpack(plan)
            footprint = block(outlines[0])
            coarse = int(tree.nearest(footprint))
            dist = float(footprint.distance(seg[coarse]))
            # Keep detailed roofs for foreground buildings and the skyline.
            if dist>1100 or (dist>650 and h<58 and floors<17 and footprint.area<1800) or (dist>265 and h<18 and floors<6 and footprint.area<850):
                continue
            faces = [p for roof in ROOF.findall(chunk) for p in polygons(roof)]
            roofs = []
            if faces:
                shapes,ys = unpack(faces)
                roofs = list(zip(ys,shapes))
                counts['lod2']+=1
            counts['selected']+=1
            yield dict(id=marker[1].decode(),name=first(NAME,header),kind=use,storeys=floors,
                       base=base,measured=h,dist=round(dist,2),s=round(float(points[coarse,0]),2),
                       outlines=outlines,roofs=roofs)


def extract(centre, raw, out):
    route = road(centre)
    out.mkdir(exist_ok=True,parents=True)
    for file in sorted(raw.glob('*_bldg_6697_op.gml')):
        target = out/(file.name[:14]+'.jsonl.gz')
        if target.is_file():
            continue
        counts=collections.Counter()
        temp = target.with_suffix('.part')
        with gzip.open(temp,'wt',compresslevel=3) as dest:
            for r in records(file,route,counts):
                dest.write(json.dumps(r,ensure_ascii=False,separators=(',',':'))+'\n')
        if not counts['read'] or counts['no_lod1']:
            raise ValueError((file.name,counts))
        temp.rename(target)
        print(file.name[:14],dict(counts),flush=True)


if __name__=='__main__':
    p = argparse.ArgumentParser(description=__doc__)
    for key in ('centre','raw','out'):
        p.add_argument(key,type=Path)
    extract(**vars(p.parse_args()))
