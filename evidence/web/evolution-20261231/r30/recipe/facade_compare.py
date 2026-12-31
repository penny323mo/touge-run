"""Matched, stationary WebKit frames from the unmodified chase camera.
Requires the original PNGs for a full rerun. Allow a subset of keys to repeat
a published pair with its JSON. Differences can include moving street displays.
"""
import json
import math
from pathlib import Path
import sys
from urllib.parse import parse_qs
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT.parent.parent/'evolution-20261230/r26/recipe'))
from surface_check import source, patch, glass, verdict, W, H


def load(p):
    return json.loads(p.read_bytes())


def validate(r, m, site):
    assert r['sha']==m['build_sha256'] and r['engine']=='27.2' and r['errors']==[]
    q=parse_qs(r['query'][1:])
    assert q['s']==[str(site[1])] and q['time']==[site[2]]
    assert q['weather']==[site[3] if len(site)>3 else 'clear']
    extra=site[4] if len(site)>4 else ''
    assert (q.get('dir')==['rev'])==('dir=rev' in extra)
    low='quality=low' in extra
    assert low==(q.get('quality')==['low'])
    for tag in ['a','b']:
        f=r[tag]
        assert f['build']==m['built_utc'] and f['track']=='TRK-15' and f['car']=='gt'
        assert f['speed']==0 and f['canvas']==[W,H] and f['pos']==r['a']['pos']
        assert f['transparency']==75 and f['q']==r['a']['q']
        if low:
            assert f['q']['msaa']==0 and abs(f['q']['render_scale']-.418964)<.0001
        else:
            assert f['q']['msaa']==2 and f['q']['render_scale']==1
            samples=[s for s in f['gl']['samples'] if (s['w'],s['h'])==(W,H)]
            assert len(samples)>=2 and all(s['request']==s['actual']==4 for s in samples)
    return r


def compare(root, name, site):
    pair=[root/d for d in ('base','release')]
    a,b=[validate(load(p/(name+'.json')),load(p/'manifest.json'),site) for p in pair]
    assert a['query']==b['query'] and a['sha']!=b['sha']
    for key in ['track','car','pos','canvas','q','transparency']:
        assert a['a'][key]==b['a'][key],(name,key)
    (one,old),(two,new)=[source(d,name) for d in pair]
    regions={'right':patch(480,75,800,145),'left':patch(130,75,350,145),
             'west':patch(60,52,240,132),'east':patch(604,52,784,132),
             'near_road':patch(232,268,315,306),'rear_glass':glass()}
    return {'source_sha256':[old,new],'query':a['query'],'pos':a['a']['pos'],
            'quality':a['a']['q'],**{k:verdict(one,two,v) for k,v in regions.items()}}


if __name__=='__main__':
    sites=load(ROOT/'recipe/sites.json')
    data={}
    offsets={}
    # Opening the side road changes the cooked contact mesh. A stopped
    # car can settle on a different centimetre. Do not include displaced
    # cameras in the matched-pixel statistics, even on the same station.
    for key in sys.argv[1:] or sites:
        site=sites[key]
        left,right=[validate(load(p/(key+'.json')),load(p/'manifest.json'),site)
                    for p in [ROOT/'base',ROOT/'release']]
        if left['a']['pos']!=right['a']['pos']:
            assert left['query']==right['query'] and left['a']['q']==right['a']['q']
            a,b=[r['a']['pos'] for r in (left,right)]
            delta=math.dist(a,b)
            assert delta < .1,(key,delta)
            offsets[key]=dict(before=a,after=b,distance_m=delta,reason='excluded: stopped pose differs')
            print('EXCLUDED',key,delta)
            continue
        item=data[key]=compare(ROOT,key,sites[key])
        print(key,*[item[k]['percent_12'] for k in ('right','left','west','east','near_road','rear_glass')],flush=True)
    if not sys.argv[1:]:
        assert len(sites)==41
        (ROOT/'test/offsets.json').write_text(json.dumps(offsets,indent=2)+'\n')
        assert len(data)>=34 and not set(offsets).intersection({
            'early','fork','open','downpour','returnLisboa','returnWet','nightEntry','budget'
        }),(len(data),offsets)
        views=('flyOver','guia','exit','open','gold','pitWall')
        assert sum(max(data[k][side]['percent_12'] for side in ('west','east'))>10.
                   for k in views)>=3
        (ROOT/'test/frames.json').write_text(json.dumps(data,indent=2)+'\n')
