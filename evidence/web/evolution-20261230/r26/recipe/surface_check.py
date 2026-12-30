"""Compare actual phone game captures. See SPEC.md for the visibility threshold.
Do not use these stationary samples to measure speed or dynamic stability.
"""
from pathlib import Path
import hashlib,itertools,json,statistics,subprocess,sys
W,H=2532,1170
def source(d,name):
    img=(d/(name+'.png')).read_bytes()
    rgba=subprocess.check_output(['ffmpeg','-v','error','-nostdin','-threads','1','-filter_threads','1',
         '-i','pipe:0','-frames:v','1','-f','rawvideo','-pix_fmt','rgb24','-'],input=img)
    assert len(rgba)==W*H*3
    return rgba,hashlib.sha256(img).hexdigest()

def patch(x1,y1,x2,y2):
    return ((x,y) for y in range(y1*3,y2*3) for x in range(x1*3,x2*3))

# Coordinates at 844x390, using the original 3x images internally. The GT
# centre pane narrows towards the front, with paint outside its rubbers.
def glass():
    for y in range(248*3,279*3):
        w=int(3*(35+(y/3-248)*.28))
        for x in range(422*3-w,422*3+w):
            yield x,y

def verdict(old,new,points):
    channels=[[0,0,0],[0,0,0]]
    changes=[]
    for x,y in points:
        offset=(y*W+x)*3
        a=old[offset:offset+3]
        b=new[offset:offset+3]
        changes.append(max(abs(a[i]-b[i]) for i in range(3)))
        for i in range(3):
            channels[0][i]+=a[i]
            channels[1][i]+=b[i]
    n=len(changes)
    return dict(n=n,channel_means=[[round(c/n,2) for c in v] for v in channels],
                median_delta=statistics.median(changes),max_delta=max(changes),
                percent_12=round(sum(d>=12 for d in changes)*100/n,2),different=sum(d>0 for d in changes))

def plate_controls(old,new):
    # On a gradient the rear of the car moves vertically in the camera.
    # Choose the plate and lamp positions from R25 alone. The old fixed
    # patches above remain in the report even where they miss the target.
    def rgb(x,y):
        k=(y*W+x)*3
        return old[k:k+3]
    rows=[]
    for y in range(321*3,360*3):
        pixels=[rgb(x,y) for x in range(410*3,434*3)]
        if sum(min(c)>144 and max(c)-min(c)<49 for c in pixels)>29:
            rows.append(y)
    runs=[list(pair[1] for pair in part) for _,part in itertools.groupby(enumerate(rows),lambda p:p[1]-p[0])]
    chosen=max(runs,key=len)
    assert 11<=len(chosen)<=21,chosen
    mid=(chosen[0]+chosen[-1])//2
    plate=[(x,y) for y in chosen[2:-2] for x in range(414*3,430*3)]
    # The lamps stay dark red in daylight. At both exposures the
    # outboard blade crosses this band relative to the plate centre.
    # Do not select by brightness or by the post-change image.
    stop=[(x,y) for y in range(mid-94,mid-87) for x in range(1096,1180)]
    red=sum(r>50 and r>1.55*max(g,b) for r,g,b in (rgb(x,y) for x,y in stop))
    assert red>len(stop)/2,(mid,red)
    return dict(plate_rows=[chosen[0],chosen[-1]],lamp_red_baseline=red,plate=verdict(old,new,plate),red_lamps=verdict(old,new,stop))

def compare(base,current,name):
    a,b=[json.loads((d/(name+'.json')).read_text()) for d in (base,current)]
    for r,path in [(a,base),(b,current)]:
        m=json.loads((path/'manifest.json').read_text())
        assert r['sha']==m['build_sha256'] and r['errors']==[]
        assert r['a']['build']==r['b']['build']==m['built_utc']
        for tag in ['a','b']:
            frame=r[tag]
            assert frame['speed']==0 and frame['canvas']==[W,H] and frame['pos']==r['a']['pos']
            assert frame['q']==r['a']['q']
    assert a['query']==b['query'] and a['engine']==b['engine']
    for key in ['track','car','pos','canvas','q','transparency']:
        assert a['a'][key]==b['a'][key],(name,key)
    (one,old),(two,new)=[source(d,name) for d in (base,current)]
    result={'source_sha256':[old,new],'query':a['query']}
    if b['a']['car']=='gt':
        for k,coords in [('glass',glass()),('left_trim',patch(373,260,381,274)),('plate',patch(413,334,431,338)),
                         ('deck',patch(384,285,460,293)),('lamp',patch(360,303,392,309)),
                         ('road',patch(372,167,473,209)),('skyline',patch(305,16,450,140))]:
            result[k]=verdict(one,two,coords)
        result['controls']=plate_controls(one,two)
        print(name,'glass',result['glass']['percent_12'],'deck',result['deck']['percent_12'],
              'plate, lights, road, sky',*(result[k]['percent_12'] for k in ('plate','lamp','road','skyline')))
    else:
        result['rear']=verdict(one,two,patch(350,227,494,342))
        print(name,'rear',result['rear']['percent_12'])
    return result

if __name__=='__main__':
    base,after=map(Path,sys.argv[1:3])
    keys=sys.argv[3:] or list(json.loads((Path(__file__).parent/'sites.json').read_text()))
    checks={name:compare(base,after,name) for name in keys}
    (after/'surfaces.json').write_text(json.dumps(checks,indent=2)+'\n')
