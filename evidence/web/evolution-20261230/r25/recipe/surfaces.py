"""Read actual 1280px screen captures. No scaling, reconstruction or colour grading.
The coordinates identify regions in the baseline, before the candidate is loaded.
Only the reverse shot offers both lit and shaded yellow panels on the same side.
"""
from pathlib import Path
import sys, hashlib, json, statistics, subprocess
SOURCE=Path(__file__).resolve().parents[1]
def frame(d,name,street=False):
    p=d/(name+'.png')
    meta=json.loads(p.with_suffix('.json').read_bytes())
    sha=hashlib.sha256(p.read_bytes()).hexdigest()
    if street:
        assert sha==meta["sha256"]
        camera=[meta[k] for k in ('eye','target','fov','width','height')]
    else:
        assert not meta['errors'] and meta['a']['q']==meta['b']['q'] and meta['a']['pos']==meta['b']['pos']
        camera=[meta['query'],meta['engine'],meta['a']['pos'],meta['a']['canvas'],meta['a']['q']]
    buf=subprocess.check_output(['ffmpeg','-nostdin','-v','error','-threads','1','-i',str(p),'-frames:v','1','-pix_fmt','rgb24','-f','rawvideo','-'])
    assert len(buf)==1280*(1280 if street else 720)*3
    return (sha, camera, buf)
def read_region(img,bounds):
    left,top,w,h=bounds
    values=[]
    for y in range(top,top+h):
        for x in range(left,left+w):
            index=3*(1280*y+x)
            r,g,b=img[index:index+3]
            values.append(.2126*r+.7152*g+.0722*b)
    return values
def compare(a,b,name,regions,street):
    u,c1,i=frame(a,name,street)
    v,c2,j=frame(b,name,street)
    assert c1==c2,(name,c1,c2)
    table={}
    for key,rect in regions.items():
        before,after=read_region(i,rect),read_region(j,rect)
        x=statistics.median(before)
        y=statistics.median(after)
        table[key]=dict(xywh=rect,before=round(x,2),after=round(y,2),delta=round(y-x,2),
             mean_absolute_change=round(statistics.mean(abs(a-b) for a,b in zip(before,after)),2))
    return dict(before=u,after=v,camera=c1,areas=table)
HOTEL={'east_walk':(565,1111,70,7),'front':(920,1105,56,6),'asphalt':(164,1135,132,18),'sky':(954,80,88,96),'lantern':(802,815,58,66)}
FORWARD={'shade':(1110,412,70,20),'road':(728,378,69,32),'rail_far':(949,359,32,16)}
REVERSE={'shade':(372,337,23,10),'road':(601,342,69,17),'light':(259,364,39,16)}
def main():
    mode,out,fn=sys.argv[1:]
    new=Path(out)
    result={}
    if mode=='hotel':
        for t in ('day','night'):
            key=t+'-ground'
            result[key]=compare(SOURCE.parent/'r24'/'look-final',new,key,HOTEL,True)
    elif mode=='rail':
        for path in sorted((SOURCE/'before-rail').glob('*.json')):
            regions=REVERSE if path.name.startswith('reverse') else FORWARD
            result[path.stem]=compare(path.parent,new,path.stem,regions,False)
    else:raise ValueError(mode)
    Path(fn).write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
    for n,r in result.items():print(n,*(k+' '+str(s['delta']) for k,s in r['areas'].items()))
if __name__=='__main__':main()
