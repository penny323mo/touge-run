"""Native stationary A/B/A lighting probe. Report 8-bit display luma, not lux.
Regions are anchored to the 1688 by 780 baseline, before changing any material.
Do not run on WebKit, a different viewport, or a custom camera.
"""
import hashlib
import json
from pathlib import Path
from statistics import mean
import subprocess
import sys

W,H=1688,780
# Clear portions of the east gold spandrel. Exclude the street fixtures,
# pillar, roofline and nearby fence. The last two patches are controls.
WALL={1609:(923,143,1030,187),1632:(977,83,1045,174),1650:(1009,41,1114,119)}
HOUSING = '--housing' in sys.argv
if HOUSING:
    # Eastern end at distance, then at the car. In the last frame the
    # end recedes behind the beam. Sample the first two street bays.
    WALL={1584:(987,52,1066,178),1609:(1140,141,1196,232),1624:(1058,128,1118,221)}
    sys.argv.remove('--housing')
ROAD=(777,358,898,412)
# StarWorld's screen animates while the car is paused. Keep it as a
# measured moving reference, and use a clear patch of sky as the control.
TOWER=(342,79,430,179)
SKY=(685,26,810,84)


def inspect(folder):
    state=json.loads((folder/'spill.json').read_bytes())
    assert state['msaa']==4 and state['scale']==1 and len(state['shots'])==9
    result={}
    for site,box in WALL.items():
        shots=[r for r in state['shots'] if r['s']==site]
        assert [r['visible'] for r in shots]==[True,False,True]
        assert [r['image'] for r in shots]==[str(site)+'-'+s+'.png' for s in ('on','off','again')]
        assert all(r['size']==[W,H] and r['energy']==16 for r in shots)
        assert all(len({str(r[k]) for r in shots})==1 for k in ('eye','beam','car'))
        samples={}
        for shot in shots:
            fn=folder/shot['image']
            assert hashlib.sha256(fn.read_bytes()).hexdigest()==shot['sha256']
            pixels=subprocess.check_output(['ffmpeg','-nostdin','-v','error','-threads','1','-filter_threads','1',
                '-i',str(fn),'-frames:v','1','-pix_fmt','rgb24','-f','rawvideo','-'])
            assert len(pixels)==W*H*3
            for tag,(x1,y1,x2,y2) in [('wall',box),('road',ROAD),('opposite',TOWER),('sky',SKY)]:
                ys=[]
                for y in range(y1,y2):
                    for x in range(x1,x2):
                        off=(W*y+x)*3
                        r,g,b=pixels[off:off+3]
                        ys.append(.2126*r+.7152*g+.0722*b)
                samples.setdefault(tag,[]).append(dict(mean=round(mean(ys),3),
                    luma_p95=round(sorted(ys)[int(.95*len(ys))],3),
                    percent_above_215=round(sum(v>215 for v in ys)*100/len(ys),3)))
        series={}
        for k,(a,b,c) in samples.items():
            series[k]=dict(on=a,off=b,again=c,
                response=round(mean([a['mean'],c['mean']])-b['mean'],3),
                repeat_error=round(abs(a['mean']-c['mean']),3))
            if k!='opposite':
                assert series[k]['repeat_error']<1.5,(folder.name,site,k,series[k])
        print(folder.name,site,'on/off/on',*(s['mean'] for s in samples['wall']),
              'headlight wall/road',*[series[k]['response'] for k in ('wall','road')])
        result[site]=series
    (folder/'luma.json').write_text(json.dumps(result,indent=2)+'\n')
    return state,result


if __name__=='__main__':
    baseline,a=inspect(Path(sys.argv[1]))
    for path in map(Path,sys.argv[2:]):
        update,b=inspect(path)
        # Require stable car position and lens for matching old and new renders.
        for old,new in zip(baseline['shots'],update['shots']):
            assert all(old[k]==new[k] for k in ['s','image','size','car','eye','beam','energy','visible']), (path,old['s'])
        for s in WALL:
            assert abs(b[s]['road']['response']-a[s]['road']['response'])<2
            assert abs(b[s]['sky']['on']['mean']-a[s]['sky']['on']['mean'])<2
            assert 0<=b[s]['wall']['response']<=a[s]['wall']['response']*.32
            assert b[s]['wall']['on']['percent_above_215']<2
            assert b[s]['wall']['on']['mean']>b[s]['wall']['off']['mean'] and b[s]['wall']['off']['mean']>=(15 if HOUSING else 22)
