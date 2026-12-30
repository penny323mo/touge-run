"""Check first hits against R25's independent in-game ceiling clearance probes.
Use the same headings for a forward and a backward drive, in world space.
"""
import csv
import hashlib
import json
import math
from pathlib import Path
import sys

scratch=Path(sys.argv[1])
output=Path(sys.argv[2])
with (scratch/'zenith.csv').open() as f:
    stations=[{k:float(v) for k,v in row.items()} for row in csv.DictReader(f)]
assert len(stations)==1536
assert all(j==s['station'] and abs(s['m']-j*6097.0062/1536)<.02 for j,s in enumerate(stations))
images=[(scratch/(name+'.bin')).read_bytes() for name in ('facets','lit_facets','dusk_facets')]
side=math.isqrt(len(images[0])//4//len(stations))
assert all(len(data)==4*side**2*len(stations)<=20*1024**2 for data in images)
assert images[0][3::4]==images[1][3::4]==images[2][3::4]
assert images[0]!=images[1]
def coord(station,x,z):
    i=(station//48*side+z)*(48*side)+station%48*side+x
    return i*4
def texel(img,k,x,z):
    i=coord(k,x,z)
    return img[i:i+4]
def probe(station,angle):
    k=min(range(1536),key=lambda i:abs(stations[i]['m']-station))
    x,y,z=angle
    div=abs(x)+abs(y)+abs(z)
    def idx(c):
        return max(0,min(side-1,int((c/div*.5+.5)*side)))
    return [list(texel(im,k,idx(x+z),idx(x-z))) for im in images]
def overhead(r):
    sky=probe(r['m'],(0,1,0))
    return {**r,'height_m':round(r['overhead']+1.38,3),'up':sky}
checks=[]
# Four distinct bridges, each also traversed by five clearance lines in Godot.
for centre,start,end in [(1356,1353.5,1358.5),(1424,1422,1427),(1923,1922,1925.5),(2007,2000,2016)]:
    hits=[overhead(r) for r in stations if start-2<=r['m']<=end+2 and 3.5<r['overhead']<7]
    assert hits and any(h['up'][0][3]>=192 for h in hits),(centre,hits)
    checks.extend(hits)
    for offset in (-13,13):
        open_sky=overhead(min(stations,key=lambda r:abs(r['m']-centre-offset)))
        assert open_sky['overhead']>=50 and open_sky['up'][0][3]<32,open_sky
        checks.append(open_sky)
# The StarWorld screen is south of the carriageway, where +Z points.
# Fixed directions give a colour test independent of gameplay rendering.
screen=[]
for r in stations:
    if 1580<=r['m']<=1655:
        aim=(-408-r['x'],19-r['y'],-265-r['z'])
        day,night,evening=probe(r['m'],aim)
        assert all(abs(d*.43+n*.57-e)<=5 for d,n,e in zip(day,night,evening)),(day,night,evening)
        screen.append(dict(m=r['m'],day=day,night=night,evening=evening))
assert sum(row['night'][2]>row['night'][0]+60 for row in screen)>=5,screen
report=dict(side=side,images=[hashlib.sha256(im).hexdigest() for im in images],bytes_loaded=len(images[0]),
            stations=len(stations),checks=checks,screen=screen)
print(len(checks),'bridge rays,',len(screen),'screen rays,',len(images[0]),'resident bytes')
output.write_text(json.dumps(report,indent=2)+'\n')
