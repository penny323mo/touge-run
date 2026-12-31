"""Test the actual C1 meshes, not just the intended drawing offsets."""
import argparse
import json
from pathlib import Path
import sys
import numpy as np

from survey import Survey
from structure import CAP, SCREEN, wall_height

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'structures'))
from circuit import Circuit
from verify import collisions, headroom


def verify(src, out, resource):
    c = Circuit(src/'alignment/centre.csv',src/'elevation/profile.csv')
    t = Survey(src)
    course = json.loads(resource.read_bytes())
    assert course['tunnels']==t.tunnels and course['overhead']==t.overhead
    # Independent route frames from the two exporters should agree.
    assert np.max(abs(c.xy-t.p[:,::2]))<.0001
    assert np.max(abs(c.right-t.r[:,::2]))<.001
    assert np.max(abs(np.array(course['samples'])[:,:3]-t.p))<.000051
    report = dict(samples=len(c.s), triangles={})
    # Consecutive open sections must not follow unrelated bridge decks.
    trench = (t.kind[:-1]=='cutting') & (t.kind[1:]=='cutting')
    delta = np.abs(np.diff(t.y+wall_height(t)))[trench]
    assert len(delta)>100 and np.max(delta)<.24
    report['coping'] = dict(steps=len(delta),max_m=round(float(delta.max()),5))
    for key in ('deck','bores'):
        with np.load(out/(key+'.npz')) as geo:
            tri = geo['p'][geo['i']]
            # Leave 2 mm at the exact inner face for float32 storage.
            ids, at = collisions(c,tri,margin=-.002,top=5.20,under=.05)
            assert len(at)==0, (key,len(at),ids[:10],np.unique(at)[:10])
            report['triangles'][key] = len(tri)
            if key=='bores':
                gap,_ = headroom(c,tri)
                roof = t.roof=='enclosed'
                assert np.all(np.isfinite(gap[roof]))
                assert np.max(gap[roof])<5.9 and np.min(gap[roof])>5.5
                assert not np.any(np.isfinite(gap[~roof]))
                report['sealed'] = dict(samples=int(roof.sum()), minimum_m=round(gap[roof].min(),4),
                                        maximum_m=round(gap[roof].max(),4))
            else:
                # Both edges share endpoint positions with TrackPath, including
                # the first and last cross section of the timed event.
                p = geo['p'][geo['c'][:,3]==0]
                assert len(p)==4*len(t.s)
                p = p.reshape(2,len(t.s),2,3)
                for j,side in enumerate((-1,1)):
                    expected = t.p+(side*t.w[:,None])*t.r
                    diff = p[j]-expected[:,None,:]
                    assert np.max(abs(diff[:,:,(0,2)])) < .001
                    assert np.max(abs(diff[:,:,1]-[-.055,.92])) < .001
                report['barrier_sections'] = 2*len(t.s)
                # The two principal Nihonbashi sight lines retain the solid
                # crash edge, with a raised open rail on the right only.
                s, h = geo['uv'].T
                for start,end in ((8554.,8700.), (8956.,9078.)):
                    band = (s>start+.1) & (s<end-.1)
                    assert not np.any(band & (geo['c'][:,3]==SCREEN))
                    rail = band & (geo['c'][:,3]==CAP) & (h>1.10)
                    assert rail.any()
                    idx = np.searchsorted(t.s, s[rail]-.002).clip(0,len(t.s)-1)
                    across = np.sum((geo['p'][rail]-t.p[idx])*t.r[idx],axis=1)
                    assert np.all(across>t.w[idx])
                    assert np.max(np.diff(np.unique(s[rail])))<4.1
                    assert h[rail].max()<2.60
                    # Feet must run into the cap, uprights into the lower
                    # channel. Check the two transverse returns as well.
                    posts = band & (geo['c'][:,3]==CAP) & (h>.91) & (h<.919)
                    assert posts.any() and np.max(np.diff(np.unique(s[posts])))<4.1
                    assert np.all(np.abs(geo['n'][posts,1])<.015)
                    normals = geo['n'][posts]
                    forward = t.f[np.searchsorted(t.s,s[posts]-.09).clip(0,len(t.s)-1)]
                    tangent = np.sum(normals*forward,axis=1)
                    assert tangent.min()<-.98 and tangent.max()>.98
                    for edge in np.unique(s[posts]):
                        above = h[rail & (s==edge)]
                        assert above.size and above.max() > (1.41 if start<8800. else 1.13)
                report['open_river_edges'] = 2
    report.update(clearance_hits=0, checked_height_m=5.2, checked_width_tolerance_m=.002)
    (out/'clearance.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report))


if __name__=='__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    for arg in ('src','out','resource'):
        cli.add_argument(arg,type=Path)
    a=cli.parse_args()
    verify(a.src,a.out,a.resource)
