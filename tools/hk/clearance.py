"""Clip Hong Kong architecture to both sloping triangles of every road quad.

Use a vertical prism instead of samples at lane centres. Facades, piers and
retaining faces can project to lines or points in plan. Interval endpoints
on each clipped polygon bound the entire linear elevation difference.
"""
import json
import sys
from pathlib import Path

import numpy as np
import shapely as sh

from streets import Street


def trim(points, edge):
    """Sutherland–Hodgman clip in 3D against a vertical half space."""
    if not points:
        return []
    out = []
    a = points[-1]
    u = edge(a)
    for b in points:
        v = edge(b)
        if (u < 0.) != (v < 0.):
            out.append(a + (b-a) * (u/(u-v)))
        if v >= 0.:
            out.append(b)
        a, u = b, v
    return out


def envelope(street, pad):
    s = street.td
    a,b = (street.at(s,k*(street.width(s)+pad)) for k in (-1.,1.))
    # The diagonal connects the left edge to the next right edge.
    return np.concatenate([np.stack([a[:-1],b[:-1],b[1:]],axis=1),
                           np.stack([a[:-1],a[1:],b[1:]],axis=1)])


def inspect(street, file, pad):
    road = envelope(street,pad)
    with np.load(file) as f:
        scene = f['p'][f['i']].astype(float)
    xz = scene[:,:,[0,2]]
    # Index even degenerate bounds. A vertical face need not enclose area.
    boxes = sh.box(*xz.min(axis=1).T,*xz.max(axis=1).T)
    pairs = sh.STRtree(boxes).query(sh.polygons(road[:,:,[0,2]]),predicate='intersects')
    a = road[:,0]
    basis = road[:,1:] - a[:,None]
    matrix = np.linalg.inv(basis[:,:,[0,2]])
    above, below, n, bad = [], [], 0, []
    for i,j in pairs.T:
        diff = scene[j]-a[i]
        uv = diff[:,[0,2]] @ matrix[i]
        h = diff[:,1]-uv @ basis[i,:,1]
        poly = list(np.column_stack((uv,h)))
        for edge in [lambda p:p[0],lambda p:p[1],lambda p:1.-p[0]-p[1]]:
            poly = trim(poly,edge)
        if not poly:
            continue
        n += 1
        lo,hi = np.asarray(poly)[:,2].min(),np.asarray(poly)[:,2].max()
        if hi <= -.05:
            below.append(hi)
        elif lo >= 5.1:
            above.append(lo)
        else:
            bad.append((round(float(street.td[i%(len(street.td)-1)]),2),int(j),round(lo,3),round(hi,3)))
    if bad:
        print(file.name,pad,'intersections',len(bad),'first',bad[:4],file=sys.stderr)
    return dict(padding_m=pad,triangles=len(scene),overlaps_checked=n,
                underside_m=min(above,default=None),surface_m=max(below,default=None),intrusions=len(bad))


def main(root):
    reports = {}
    layers = {
        '16': {'streets': ('terrain','structures','street','tunnel'),
               'harbour': ('district','landmarks'), 'horizon': ('skyline','viaduct','hills')},
        '17': {'twisk': ('terrain','landmarks','district','hills'), 'street17': ('street',)}
    }
    for route,groups in layers.items():
        road = Street(root/('road/trk'+route+'.csv'),None)
        for folder,parts in groups.items():
            for layer in parts:
                # Tunnel includes the next carriageway and raised median.
                # Keep the 12 cm kerb out of the driveable envelope.
                margins = [-.12] if layer=='tunnel' else [.15]
                if folder=='streets' and layer!='tunnel':
                    margins.append(.75)
                reports[route+'/'+layer] = [inspect(road,root/folder/(layer+'.npz'),pad) for pad in margins]
    print(json.dumps(reports,indent=2))
    for key in ('16/structures','16/tunnel'):
        assert all(r['underside_m'] is not None for r in reports[key]), key
    return int(any(r['intrusions'] or not r['triangles'] for group in reports.values() for r in group))


if __name__=='__main__':
    sys.exit(main(Path(sys.argv[1])))
