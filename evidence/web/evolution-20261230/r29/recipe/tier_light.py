"""Compare fixed mobile-style render probes, 8-bit display luma, not lux.
All boxes in baseline 844x390 coordinates. Decode PNGs at their original 2x size.
"""
from pathlib import Path
import json, hashlib, subprocess, sys
import numpy as np

# Avoid lamp heads, sign faces and painted road lines in the seat samples.
REGIONS = {
    4238: (244,111,329,149),
    4248: (426,106,481,148),
    4256: (456,108,537,150),
    4272: (540,120,589,150),
    1774: (296,115,336,147),
    1812: (252,117,292,147)
}
RAIL = {4248:(431,184,462,190),4256:(474,181,492,187)}
LANE = (380,204,448,226)
SKY = (310,6,374,36)


def load(folder):
    state=json.loads((folder/'spill.json').read_text())
    assert state['msaa']==4 and state['scale']==1 and len(state['shots'])==12
    raw={}
    for shot in state['shots']:
        p=folder/shot['image']
        assert p.parent==folder and shot['size']==[1688,780]
        assert hashlib.sha256(p.read_bytes()).hexdigest()==shot['sha256']
        assert shot['energy']==16
        buf=subprocess.check_output(['ffmpeg','-nostdin','-v','error','-threads','1','-filter_threads','1',
                '-i',str(p),'-frames:v','1','-pix_fmt','rgb24','-f','rawvideo','-'])
        rgb=np.frombuffer(buf,dtype=np.uint8).reshape(780,1688,3)
        y=rgb[:,:,0]*.2126+rgb[:,:,1]*.7152+rgb[:,:,2]*.0722
        raw.setdefault(shot['s'],[]).append(y)
    result={}
    for s,images in raw.items():
        assert [q['visible'] for q in state['shots'] if q['s']==s]==[True,False,True]
        regions={'lane':LANE}
        if s in REGIONS: regions['tier']=REGIONS[s]
        if s in RAIL: regions.update(rail=RAIL[s],sky=SKY)
        result[s]={}
        for label,box in regions.items():
            x,y,u,v=[c*2 for c in box]
            data=np.stack([l[y:v,x:u] for l in images])
            a,b,c=[float(l.mean()) for l in data]
            result[s][label]=dict(on=round(a,3),off=round(b,3),again=round(c,3),
                response=round((a+c)*.5-b,3),repeat=round(abs(a-c),3),
                over215=round(float((data[0]>215).mean())*100,2))
    (folder/'response.json').write_text(json.dumps(result,indent=2)+'\n')
    return state,result


def check(a,b):
    first,old=load(a)
    second,new=load(b)
    assert first['reverse']==second['reverse']
    for u,v in zip(first['shots'],second['shots']):
        assert all(u[k]==v[k] for k in ('s','image','size','car','eye','beam','visible','energy')), (u['s'],'position mismatch')
    for s in old:
        if 'tier' in old[s]:
            print(s, 'seat before', old[s]['tier'],'after',new[s]['tier'])
        for field in ('lane','rail','sky'):
            if field not in old[s]: continue
            delta=abs(old[s][field]['response']-new[s][field]['response'])
            print(s,field,'response delta',round(delta,2))
            assert delta<=3
        if s in RAIL:
            assert 35<=new[s]['tier']['on']<=118
            assert abs(new[s]['tier']['response'])<=old[s]['tier']['response']*.25
            assert new[s]['tier']['repeat']<=3


if __name__=='__main__':
    check(*map(Path,sys.argv[1:]))
