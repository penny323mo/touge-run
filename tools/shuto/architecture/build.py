"""Bake C1's three indexed architecture layers without any network requests."""
import argparse
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path

import numpy as np
import shapely as sh

from monuments import build as detail
from nihonbashi import dia, nomura, tokiwabashi
from quays import graphite, post_office, service_front
from prepare import Course, SPECIAL
from stock import Building, Skyline, Surface, read_data

DATA = Path(__file__).resolve().parent / 'data'
LAYERS = {'d':'district', 'l':'landmarks', 's':'skyline'}


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def landmark_stats(b, course, mesh, start):
    count, panels, batches = start
    slabs = [np.asarray(q[0]) for q in mesh.panels[panels:]]
    slabs.extend(a.reshape(-1,3) for a,_,_ in mesh.blocks[batches:])
    xyz = np.concatenate(slabs)
    i = b.station
    u = course.xz[i+1] - course.xz[i]
    p = sh.union_all(b.levels[0][1]).centroid
    dx,dz = np.array([p.x,p.y])-course.xz[i]
    right = (u[0]*dz-u[1]*dx)>0
    return dict(id=b.id, name=SPECIAL[b.id], nearest_exposed_station_m=float(course.s[i]),
                side='right' if right else 'left', survey_edge_to_axis_m=b.d,
                centre_xz_m=[round(p.x,2),round(p.y,2)], tiers=len(b.levels),
                base_tp_m=round(b.base,2), height_m=round(float(xyz[:,1].max())-b.base,2),
                faces=mesh.count-count)


RIVERSIDE = {
    '27d27cc1': dia, '2972ed36': nomura, 'ec8404da': tokiwabashi,
    '548a6371': graphite, 'd004543d': post_office,
    '874ae7cd': service_front, 'c205096d': service_front,
}


def draw(mesh, b, sky=None):
    if b.id in RIVERSIDE:
        RIVERSIDE[b.id](mesh,b)
    elif b.kind=='l':
        detail(mesh,b)
    else:
        b.stock(mesh,sky)


def bake(centre, profile, out, data=DATA):
    rows, src = read_data(data)
    out.mkdir(exist_ok=True,parents=True)
    for path, key in [(centre,'centre_sha256'), (profile,'elevation_sha256')]:
        if digest(path)!=src[key]:
            raise ValueError(f'{key} changed. Regenerate the C1 plans using prepare.py.')
    route = Course(centre,profile)
    if len(rows)!=len(set(r['g'] for r in rows)):
        raise ValueError('Duplicate building ID')
    report = dict(source=src['plans_json_sha256'], centre=src['centre_sha256'],
                  elevation=src['elevation_sha256'], layers={}, sites=[])
    total = 0
    for tag, layer in LAYERS.items():
        mesh = Surface()
        sky = Skyline(rows) if tag=='s' else None
        histogram = Counter()
        forms = Counter()
        count = 0
        for row in rows:
            if row['m']!=tag:
                continue
            b = Building(row,route)
            start = (mesh.count,len(mesh.panels),len(mesh.blocks))
            draw(mesh,b,sky)
            if tag=='l':
                report['sites'].append(landmark_stats(b,route,mesh,start))
            else:
                forms[b.mode] += 1
            count += 1
            histogram[int(b.d//50)*50] += mesh.count-start[0]
        q = mesh.arrays()
        if count!=src['counts'][tag] or mesh.slivers or mesh.repeats:
            raise ValueError((layer,count,mesh.slivers,mesh.repeats))
        dest = out/(layer+'.npz')
        np.savez(out/(layer+'.part.npz'),**q)
        (out/(layer+'.part.npz')).replace(dest)
        report['layers'][layer] = dict(buildings=count, vertices=len(q['p']), faces=len(q['i']),
            sha256=digest(dest), faces_by_lower_distance_m=dict(histogram))
        if forms:
            report['layers'][layer]['facade_families'] = dict(forms)
        total += len(q['i'])
        print(layer,count,len(q['i']),flush=True)
    if set(item['id'] for item in report['sites'])!=SPECIAL.keys():
        raise ValueError('Missing landmark')
    if not 300000<=total<=440000:
        raise ValueError(f'{total} faces outside the agreed C1 range')
    report['sites'].sort(key=lambda r:r['nearest_exposed_station_m'])
    report['faces']=total
    (out/'architecture.json').write_text(json.dumps(report,indent=2,sort_keys=True)+'\n')
    print(total, 'faces')


if __name__=='__main__':
    p = argparse.ArgumentParser(description=__doc__)
    for k in ('centre','profile','out'):
        p.add_argument(k,type=Path)
    p.add_argument('--data',type=Path,default=DATA)
    bake(**vars(p.parse_args()))
