"""Select conspicuous PLATEAU buildings and recover stepped roof footprints.

A broad podium and a narrow high-rise can have the same measured height.
Cluster the roof surfaces by actual level, retain each upper plan in place,
then quantise the local coordinates to centimetres for deterministic baking.
"""
import argparse
import collections
import csv
import gzip
import hashlib
import json
import math
from pathlib import Path

import numpy as np
import shapely as sh

from scan import block, road


SPECIAL = {
    '7aff4a51': 'Tokyo Tower', '1867a421': 'The Prince Park Tower Tokyo', 'e1565e4f': 'Zojoji',
    '433bc5b3': 'Azabudai Hills Mori JP Tower', 'fbf728df': 'Toranomon Station Tower',
    '96c9d242': 'Toranomon Hills', '6006c155': 'Roppongi Hills', 'e9cf689b': 'Tokyo Midtown',
    '5545a210': 'Roppongi Grand Tower', '46d4fde0': 'Izumi Garden', '70d589f5': 'Ark Hills',
    '5114fe31': 'Akasaka Intercity AIR', '051c4801': 'Science Museum',
    'd4c6fe12': 'Nippon Budokan', 'b9cd8027': 'Palaceside Building',
    '3dc2d170': 'National Museum of Modern Art', '36eafd32': 'Takebashi crossing',
    '29ca007f': 'JA Building', '1902e359': 'Otemachi Grand Cube',
    '71e4dcdd': 'Otemachi South Tower', 'd07a05ac': 'Nikkei Building',
    '55be59b9': 'Bank of Japan', '6c22d3d1': 'Nihombashi department store',
    '27d27cc1': 'Edobashi riverfront', '60a2bd45': 'Tokyo Stock Exchange',
    '76445d39': 'Shiodome City Center', 'adbbc1eb': 'Dentsu Headquarters',
    'a9f2c24c': 'Takeshiba offices', 'c8cd1a8a': 'Shiodome TV tower',
    'bd7748f9': 'Shiodome apartments', '2ba068a7': 'Hamamatsucho offices'
}


def polygons(g):
    if g.is_empty:
        return
    if g.geom_type=='Polygon':
        if g.area>.01:
            yield g
    elif hasattr(g,'geoms'):
        for part in g.geoms:
            yield from polygons(part)


def valid(g):
    return g if g.is_valid else g.buffer(0)


def cleaned(g, tol, threshold):
    """Form connected storeys, suppress narrow equipment seams and tiny holes."""
    g = valid(g)
    out = []
    for part in polygons(g):
        if part.area < threshold:
            continue
        simple = part.simplify(tol)
        if simple.area < part.area*.77 or simple.area > part.area*1.22:
            simple = part.simplify(tol*.32)
        holes = [h for h in simple.interiors if sh.Polygon(h).area > max(35.,tol*tol*12)]
        out.append(sh.Polygon(simple.exterior,holes))
    return sh.union_all(out)


def normalise(g):
    g = sh.set_precision(valid(g), .01)
    def ring(r):
        return np.rint(np.asarray(r.coords)[:-1]*100.).astype(int).tolist()
    return [[ring(p.exterior)]+[ring(inner) for inner in p.interiors]
            for p in polygons(g) if p.area>1.]


def tiers(row, footprint, maximum, category):
    """Each tier carries only the plan of roofs above its base."""
    base = row['base']
    dist = row['dist']
    close = category=='landmarks' or dist<50.
    moderate = close or dist<125.
    # At a kilometre, an office floor is scarcely a pixel tall but a whole
    # setback still occupies several pixels. Preserve surveyed roof clusters
    # on the high-rise skyline, keeping the original ground plan and street.
    tower = category=='skyline' and maximum>=76.
    area = footprint.area
    tol = (.32 if category=='landmarks' else .49 if close else 1.05 if moderate else 2.9)
    tol = min(tol, math.sqrt(area)*.13)
    low = cleaned(footprint, tol, 1.4 if close else 3.8)
    if low.is_empty:
        return []
    if not row['roofs'] or (maximum<18 and not close):
        return [(base+maximum,low)]
    faces = []
    for (bottom,mid,top),plan in row['roofs']:
        face = valid(block(plan))
        if face.area>.35 and mid>base+.65 and top <= base+maximum+.25:
            # For a pitched pair keep the eave height in the lower mass.
            faces.append((mid,face))
    if not faces:
        return [(base+maximum,low)]
    ordered = sorted(faces, key=lambda pair:-pair[1].area)
    # Pick the broadest distinct levels. A cluster of rooftop fans should
    # never turn the whole building into the height of its tallest fitting.
    delta = 3.2 if close else 3.8 if tower else 5.2 if moderate else 9.
    count = 4 if category=='landmarks' else 3 if close else 2 if moderate or maximum>75 else 1
    fraction = .014 if close else .052
    if tower:
        count = 5 if maximum>=115. else 3
        fraction = .011 if maximum>=115. else .022
    levels = []
    for z,part in ordered:
        if levels and part.area < max(5.,area*fraction):
            break
        if all(abs(z-other)>delta for other in levels):
            levels.append(z)
        if len(levels)==count:
            break
    biggest = max(h for h,p in faces if p.area>=min(7.,ordered[0][1].area))
    # The surveyed equipment crown can sit just one storey above the upper
    # terrace. Its visibility should not depend on the height of the tower.
    crown_gap = delta if tower else max(7.,maximum*.1)
    if biggest>max(levels)+crown_gap:
        levels.append(biggest)
    # At the Bank of Japan, numerous small pitched copper roof faces
    # cover more land together than any single one of the four flat
    # office tiers. Retain the measured median ridge of the main hall.
    if row['id'].startswith('55be59b9-'):
        pitched = [h for h,face in faces if 22.<h<26. and face.area>3.]
        if len(pitched)<5:
            raise ValueError('Missing historic Bank of Japan roof survey')
        levels.append(float(np.median(pitched)))
    levels.sort()
    # A lightly sloped parapet can share a single high edge with its core.
    if base+maximum-levels[-1]<3.75:
        levels[-1] = base+maximum
    layers = [(levels[0],low)]
    for lower,z in zip(levels,levels[1:]):
        shapes = [p for h,p in faces if h>(lower+z)*.5]
        step = sh.union_all(shapes,grid_size=.025)
        r = .34 if close else .83
        step = step.buffer(r,join_style='mitre').buffer(-r,join_style='mitre')
        roof_tol = min(tol,1.35) if tower else tol
        cutoff = .003 if close else .007 if tower else .012
        step = cleaned(step.intersection(layers[-1][1]),roof_tol,max(5.,area*cutoff))
        if step.is_empty:
            break
        if step.area>layers[-1][1].area*.955:
            layers[-1]=(z,layers[-1][1])
        else:
            layers.append((z,step))
    return layers


class Course:
    def __init__(self,centre,profile):
        points,xz,seg,_=road(centre)
        with profile.open() as f:
            travel = list(csv.DictReader(f))
        self.s = points[:,0]
        self.y = np.array([float(r['y_m']) for r in travel])
        self.xz = xz
        assert np.max(abs(self.s - [float(r['s_m']) for r in travel])) < .0005
        self.open = np.array([r['kind']!='tunnel' for r in travel],bool)
        self.stations = np.where(self.open[:-1] & self.open[1:])[0]
        self.seg = seg
        self.visible = sh.STRtree(seg[self.stations])
        axis = np.roll(xz,-1,axis=0)-np.roll(xz,1,axis=0)
        axis[[0,-1]] = xz[1]-xz[-2]
        axis /= np.linalg.norm(axis,axis=1)[:,None]
        side = np.column_stack([-axis[:,1],axis[:,0]])
        cross = side*(points[:,4:5]*.5+.75+1.55)
        left,right = xz-cross,xz+cross
        faces = np.stack([left[:-1],right[:-1],right[1:],left[1:]],axis=1)
        self.space = sh.union_all(sh.polygons(faces[self.stations]),grid_size=.005)
        sh.prepare(self.space)

    def nearest(self,p):
        i = self.stations[int(self.visible.nearest(p))]
        return i,float(p.distance(self.seg[i]))


def choose(d,h,a,main):
    if main:
        return 'landmarks'
    if h < 3 or a < 13 or d>1100:
        return ''
    if d<70:
        return 'district'
    if d<140 and (h>=11.5 or a>390):
        return 'district'
    if (d<245 and h>23 and a>220) or (h>=max(28.,(d-125.)*.156) and a>92):
        return 'skyline'
    return ''


def form(row,course,counters):
    profiles = row['roofs']
    h=max((roof[0][2]-row['base'] for roof in profiles),default=row['measured'])
    if not 0<h<350:
        counters['invalid_height'] += 1
        return None
    footprint = sh.union_all([valid(block(poly)) for poly in row['outlines']])
    tag = row['id'][:8]
    station,distance = course.nearest(footprint)
    kind = choose(distance,h,footprint.area,tag in SPECIAL)
    if not kind:
        return None
    row['dist'] = distance
    stacks=tiers(row,footprint,h,kind)
    accepted=[]
    for z,shape in stacks:
        if course.space.intersects(shape):
            shape = shape.difference(course.space)
            counters['cut_tiers'] += 1
        outlines = normalise(shape)
        if not outlines:
            break
        accepted.append([round(z*100),outlines])
    if not accepted:
        counters['omitted'] += 1
        return None
    floors = row['storeys']
    if not 1<=floors<110:
        floors = 0
    return dict(g=row['id'],m=kind[0],b=round(row['base']*100),u=row['kind'],f=floors,
                s=int(station),d=round(distance,2),levels=accepted)


def select(centre,profile,manifest,scans,out):
    course = Course(centre,profile)
    out.mkdir(exist_ok=True,parents=True)
    source = json.loads(manifest.read_bytes())
    source['elevation_sha256']=hashlib.sha256(profile.read_bytes()).hexdigest()
    assert source['centre_sha256']==hashlib.sha256(centre.read_bytes()).hexdigest()
    seen=set()
    forms=[]
    counters=collections.Counter()
    for member in sorted(source['members']):
        cache=scans/(member[:14]+'.jsonl.gz')
        with gzip.open(cache,'rt') as f:
            for line in f:
                row=json.loads(line)
                if row['id'] in seen:
                    continue
                seen.add(row['id'])
                data=form(row,course,counters)
                if data is not None:
                    forms.append(data)
                    counters[data['m']] += 1
                    counters['lod2' if row['roofs'] else 'lod1'] += 1
                    if len(data['levels'])>1:
                        counters['stepped'] += 1
        print(member[:14],len(forms),flush=True)
    counters['candidates']=len(seen)
    forms.sort(key=lambda row:row['g'])
    ids = {row['g'][:8] for row in forms}
    assert len(ids)==len(forms)
    assert not (SPECIAL.keys()-ids), SPECIAL.keys()-ids
    raw=(json.dumps(forms,separators=(',',':'))+'\n').encode()
    (out/'plans.json.gz').write_bytes(gzip.compress(raw,compresslevel=9,mtime=0))
    source['counts']=dict(counters)
    source['plans_json_sha256']=hashlib.sha256(raw).hexdigest()
    (out/'source.json').write_text(json.dumps(source,sort_keys=True,indent=2)+'\n')
    print(source['counts'],flush=True)


if __name__=='__main__':
    p = argparse.ArgumentParser(description=__doc__)
    for key in ('centre','profile','manifest','scans','out'):
        p.add_argument(key,type=Path)
    select(**vars(p.parse_args()))
