"""Convert the ODbL road and the owner's GTAmo building database to one metre-space.
Run in Touge Run with the research osm folder and the GTAmo public/macao.json.gz file.
python3 tools/guia/compile.py <osm> <macao.json.gz> <scratch>
"""
import csv, gzip, json, sys
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter1d, map_coordinates
from relief import read_coast, heights
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree
from shapely.geometry import LineString, Polygon, Point
from pyproj import Transformer

source, city_file, scratch = map(Path,sys.argv[1:])
city = json.load(gzip.open(city_file))
meta = city['meta']
assert meta['sha256'].startswith('6e71567d04fb')
c, s = meta['rotation']
projection = Transformer.from_crs(4326, meta['crs'], always_xy=True)
def at(lon, lat):
    east,north=projection.transform(lon,lat)
    return c*east+s*north, s*east-c*north
def back(x,z):
    return projection.transform(c*x+s*z, s*x-c*z, direction='INVERSE')
areas=read_coast(scratch,at)
def distances(line):
    return np.r_[0,np.cumsum(np.linalg.norm(np.diff(line,axis=0),axis=1))]
def interp(line,d,x):
    return np.stack([np.interp(x,d,v) for v in line.T],axis=1)
vertices=list(csv.DictReader((source/'vertices.csv').open()))
assert len(vertices)==380 and vertices[0]['osm_node']==vertices[-1]['osm_node']
raw=np.array([at(float(a['longitude']),float(a['latitude'])) for a in vertices])
d=distances(raw)
# Sample the closed survey at half-metre intervals before filtering. Preserve
# the local hinge at Melco, where adjacent road arms are barely a car apart.
step=d[-1]/round(d[-1]*2)
a=np.arange(round(d[-1]*2))*step
def smooth(v,m):
    return gaussian_filter1d(v,m/step,axis=0,mode='wrap')
line=interp(raw,d,a)
blend=np.clip((abs(a-5404)-7)/18,0,1)[:,None]
line=smooth(line,1.05)*(1-blend)+smooth(line,4.4)*blend
# The mapped public turn is too tight for the race barriers. Blend a
# widened approach into both arms without translating the surrounding blocks.
direction=np.roll(line,-1,axis=0)-np.roll(line,1,axis=0)
direction/=np.linalg.norm(direction,axis=1)[:,None]
outward=np.c_[direction[:,1],-direction[:,0]]
weight=np.clip((52-abs(a-5405))/40,0,1)[:,None]
line+=weight**2*(3-2*weight)*(outward*3.25+np.array([1.5,1.25]))
# Heights and wall-to-wall widths are original design estimates in metres.
# Public lap accounts place the climb after Lisboa and the descent on
# both sides of Melco. Preserve an actual downhill run on Fisherman's.
grade=np.array([[0,3],[500,3],[1220,3.6],[1840,4],[2450,3.3],[2650,3.6],
    [2770,5],[2830,6.5],[3010,17],[3200,25],[3390,31],[3520,33],
    [3670,29],[3790,26],[3890,27.5],[4030,26],[4110,27],[4240,22],
    [4330,21],[4440,22.8],[4560,21],[4710,15],[4810,18.5],[4950,24],
    [5060,25.2],[5180,24.3],[5310,22.8],[5400,19.6],[5500,14.1],
    [5620,7.2],[5710,4.5],[5810,3],[6100,3]])
width=np.array([[0,11],[350,11.2],[510,10.6],[630,12.4],[1010,12.4],[1350,13],[1800,14],[2300,14],[2550,13],[2620,12],[2664,9.5],[2810,9],[3100,8.8],[3370,8.3],[3600,8.5],[3870,8],[4060,9.1],[4230,8.3],[4420,8.2],[4630,8],[5030,8.7],[5250,8.9],[5370,7],[5417,7],[5470,8.8],[5800,11],[6100,11]])
y=PchipInterpolator(*grade.T)(a)
widths=PchipInterpolator(*width.T)(a)
# A provisional gantry on the pit straight, not a survey of the timing wires.
origin=round(804/step)
v=np.roll(np.c_[line[:,0],y,line[:,1],widths*0.5],-origin,axis=0)
v=np.vstack([v,v[0]])
dist=distances(v[:,[0,2]])
n=round(dist[-1]/2)
q=interp(v,dist,np.linspace(0,dist[-1],n+1))
diff=np.roll(q[:-1,[0,2]],-1,axis=0)-np.roll(q[:-1,[0,2]],1,axis=0)
angles=np.arctan2(-diff[:,0],-diff[:,1])
k=np.angle(np.exp(1j*(np.roll(angles,-1)-np.roll(angles,1))))/(dist[-1]/n*2)
k[abs(k)<.00145]=0
track=np.c_[q[:-1],angles,k]
xz=track[:,[0,2]]
tree=cKDTree(xz)
lap=LineString(q[:,[0,2]])
assert lap.is_ring and 6070<lap.length<6110
edge=np.c_[np.cos(angles),-np.sin(angles)]*q[:-1,3:4]
for side in [-1,1]:
    ring=Polygon(xz+side*edge)
    if not ring.is_valid:
        from shapely.validation import explain_validity
        raise ValueError(explain_validity(ring))
# OSM polygons for surrounding streets and skyline. Remove overlap with the
# bespoke model set, the road envelope, and the temporary pit structures.
special={230576208,192182404,192182405,356056416,699456294,807699986,807699987,807699988,823044818,823044821,205784457,205784478}
corridor=Polygon(xz-edge).symmetric_difference(Polygon(xz+edge)).buffer(.55)
stands=LineString(np.vstack((xz[-104:],xz[:101]))).buffer(22)
lots=[]
for b in city['buildings']:
    pts=np.array(b['points'])
    if len(pts)<3 or tree.query(pts.mean(0))[0]>370 or b['id'] in special:continue
    p=Polygon(pts)
    if not p.is_valid or p.area<26 or p.intersects(stands):continue
    sep=lap.distance(p)
    if sep>240 and (b['height'] or 0)<67:continue
    if sep>345:continue
    if sep<10 and p.intersects(corridor):continue
    if b.get('kind') in ('roof','carport','construction'): continue
    nearest=tree.query(pts)[1]
    foot=max(2.5,float(np.min(track[nearest,1]))-.9)
    height=b['height'] or (b['levels'] or (3+b['id']%6))*3.15
    if height<3:continue
    contour=list(p.simplify(.4 if sep<85 else 1.4).exterior.coords)[:-1]
    lots.append([b['id'],round(foot,2),round(height,2),b['heightSource'],contour])
# Keep source lot data separate from artwork for re-use under the ODbL.
result={'source':meta['source'],'attribution':meta['attribution'],'licence':meta['licence'],'projection':meta['crs'],'rotation':[c,s],
        'relation':8877949,'version':54,'origin_m':804,'description':'clockwise. height and half-width estimated. x,y,z,half width,heading,curvature',
        'length':round(dist[-1],4),'samples':track.round(6).tolist()}
def save(path,value):
    Path(path).write_text(json.dumps(value,ensure_ascii=False,separators=(',',':'))+'\n')
save('game/resources/guia.json',result)
result['lots']=lots
result['lot_fields']=['osm id','estimated base','height','height source','XZ ring']
save('web/guia.json',result)
stats={'survey_m':round(d[-1],3),'game_m':result['length'],'closed':lap.is_ring,'points':n,
       'mean_gap_m':round(np.mean([lap.distance(Point(p)) for p in raw]),3),'max_line_gap_m':round(LineString(raw).hausdorff_distance(lap),3),
       'min_radius_m':round(1/max(abs(k)),2),'height_span_m':round(np.ptp(q[:,1]),3),'lots':len(lots),'width_range_m':[round(float(f(q[:,3])*2),2) for f in (min,max)]}
save(scratch/'survey.json',stats)
print(stats)
for i in np.argsort(abs(k))[-8:]: print(i,round(i*dist[-1]/n,1),track[i].round(3))

# Grid with a conservative road cut. GIS building footprints, not the centre
# of each building, determine whether a tree has room to grow.
from shapely import STRtree
from scipy.ndimage import gaussian_filter
from PIL import Image,ImageDraw
cell=7
ox,oz=np.floor(xz.min(0))-425
gx,gz=np.meshgrid(np.arange(ox,xz[:,0].max()+425,cell),np.arange(oz,xz[:,1].max()+425,cell))
dist,j=tree.query(np.stack((gx,gz),axis=2))
ground,hills=heights(scratch,back,gx,gz,dist,j,track[j,1],areas)
# At Melco a single grid vertex may be next to the upper AND lower arm.
# Clip against every overlapping road section, not just the nearest arm.
# Every triangle that can meet a section has all vertices within its
# half-width plus the grid diagonal.
for x,y,z,radius,_,_ in track:
    reach=radius + np.sqrt(2)*cell + 1.2
    i,j=int((x-ox)/cell),int((z-oz)/cell)
    box_y,box_x=slice(j-3,j+5),slice(i-3,i+5)
    distance=np.hypot(gx[box_y,box_x]-x,gz[box_y,box_x]-z)
    limits=y-.66 + np.maximum(0,distance-reach)*1.1
    region=ground[box_y,box_x]
    np.minimum(region,limits,out=region)
def ground_at(x,z):
    return float(map_coordinates(ground,[[(z-oz)/cell],[(x-ox)/cell]],order=1,mode='nearest')[0])
for lot in lots:
    lot[1]=round(min(ground_at(x,z) for x,z in lot[4]),2)
save(scratch/'ground.json',dict(x=ox,z=oz,step=cell,y=ground.round(2).tolist(),green=hills.round(2).tolist()))
print('relief',ground_at(4,-849),ground_at(876,-1328),ground_at(1018,-991))
obstacles=STRtree([Polygon(b[-1]) for b in lots])
rng=np.random.default_rng(8877949)
woods=[]
for i,row in enumerate(track):
    hill=2100<i*2<4550
    if i%3 or not hill and (i%6 or i<120 or i>2890):continue
    for side in (-1,1):
        for lane in range(3 if hill else 1):
            if rng.random()>(.74 if hill else .61):continue
            if 4560<i*2<4640 and side==1:continue
            if 3240<i*2<3820 and side>0 and (lane or i%12):continue
            x,z=xz[i]+side*edge[i]/row[3]*(row[3]+rng.uniform(3,7)+lane*rng.uniform(8,15))
            distance,j=tree.query((x,z))
            h=rng.uniform(7.4,15.2 if hill else 10.2)
            if distance<track[j,3]+h*.24 or len(obstacles.query(Point(x,z).buffer(1.5),predicate='intersects')):continue
            if areas[20533571].contains(Point(x,z)):continue
            woods.append([x,ground_at(x,z)-.36,z,h,rng.uniform(0,6.28),rng.uniform(.68,1.06)])
# Additional crowns only inside the mapped parks. Keep the promenade,
# fortress apron, built lots and road cut clear.
for area_id in (1866845042,1287254020):
    park=areas[area_id]
    west,north,east,south=park.bounds
    for x,z in rng.uniform([west,north],[east,south],size=(1600 if area_id==1866845042 else 100,2)):
        pt=Point(x,z)
        if not park.contains(pt) or tree.query((x,z))[0]<30:continue
        if areas[809338792].distance(pt)<21 or len(obstacles.query(pt.buffer(2),predicate='intersects')):continue
        woods.append([x,ground_at(x,z)-1.0,z,rng.uniform(6,12),rng.uniform(0,6.28),rng.uniform(.7,1.15)])
save(scratch/'woods.json',np.round(woods,3).tolist())
print('trees',len(woods))

# Rasterize sun-projected building outlines and broken crowns in plan, then
# sample a narrow atlas along the road. Each tile covers 10.24 m laterally.
# Clamp the two wide verges in the shader so they cannot read a neighbour.
r=2
extent=(int(gx.ptp()*r) if hasattr(gx,'ptp') else int(np.ptp(gx)*r),int(np.ptp(gz)*r))
def polygon(coords, value=218):
    draw.polygon([((x-ox)*r,(z-oz)*r) for x,z in coords],fill=value)
rows=int(np.ceil(result['length']/.16/1016))
at_m=np.clip((np.arange(rows*1016)+.5)*.16,0,result['length'])
smp=interp(np.vstack([track,track[0]]),np.linspace(0,result['length'],len(track)+1),at_m)
lat=(np.arange(64)+.5-32)*.16
xx=(smp[:,0:1]+np.cos(smp[:,4:5])*lat-ox)*r
zz=(smp[:,2:3]-np.sin(smp[:,4:5])*lat-oz)*r
for key,elev,az in [('day',35,-56),('dusk',12,177.5),('dawn',8.5,-23)]:
    shift=-np.array([np.sin(np.radians(az)),np.cos(np.radians(az))])/np.tan(np.radians(elev))
    image=Image.new('L',extent)
    draw=ImageDraw.Draw(image)
    for _,_,h,_,pts in lots:
        ring=np.array(pts)
        offset=shift*min(h,120)
        polygon(ring+offset)
        for u,v in zip(ring,np.roll(ring,1,axis=0)):
            polygon([u,v,v+offset,u+offset])
    for side in [-1,1]:
        for i in range(-87,80,3):
            base=xz[i]+side*edge[i]*1.38
            along=-np.array([np.sin(angles[i]),np.cos(angles[i])])*7
            roof=np.array([base,base+side*edge[i]*1.7,base+side*edge[i]*1.7+along,base+along])
            polygon(roof+shift*(8 if side==-1 else 12))
    for x,y,z,h,_,spread in woods:
        for leaf in range(9):
            cx,cz=(np.array([x-ox,z-oz])+shift*h*rng.uniform(.58,.9)+rng.normal(0,h*.119,2))*r
            radius=h*spread*r*rng.uniform(.062,.146)
            draw.ellipse((cx-radius,cz-radius,cx+radius,cz+radius),fill=153)
    values=np.array(image)[zz.astype(int),xx.astype(int)]
    values=gaussian_filter(values.astype(float),1.2).astype(np.uint8)
    atlas=np.hstack([values[np.clip(i*1016+np.arange(-4,1020),0,len(values)-1)] for i in range(rows)])
    (scratch/(key+'.raw')).write_bytes(atlas.tobytes())

# A reconstructible land-use layer. Polygons crossing the bounding box are
# clipped to a local tile, then rasterized offline, never streamed from OSM.
from shapely.geometry import box
bounds=box(-1400,-2200,2100,600)
plan=Image.new('RGB',(3500,2800),(0,0,255))
pen=ImageDraw.Draw(plan)
layers={}
def stamp(pts):
    return [(round(float(u)+1400),round(float(v)+2200)) for u,v in pts]
for name,color in [('land',(0,0,0)),('water',(0,0,255)),('parks',(0,255,0))]:
    layers[name]=[]
    for elem in city[name]:
        if len(elem['points'])<3:continue
        poly=Polygon(elem['points'])
        if not poly.is_valid:poly=poly.buffer(0)
        if not poly.intersects(bounds):continue
        clipped=poly.intersection(bounds)
        for item in getattr(clipped,'geoms',[clipped]):
            if item.geom_type!='Polygon' or item.area<10:continue
            ring=np.round(item.simplify(.7).exterior.coords,2).tolist()
            layers[name].append(ring)
            pen.polygon(stamp(ring),fill=color)
reservoir=np.round(areas[20533571].simplify(.28).exterior.coords,2).tolist()
layers['water'].append(reservoir)
pen.polygon(stamp(reservoir),fill=(0,0,255))
layers['streets']=[]
for item in city['roads']:
    if item['tunnel'] or len(item['points'])<2:continue
    road=LineString(item['points'])
    if not road.intersects(bounds) or road.distance(lap)>300:continue
    pts=np.array(road.simplify(.5).coords).round(2).tolist()
    width=float(item['width'] or 5)
    layers['streets'].append([item['id'],width,pts])
    pen.line(stamp(pts),fill=(255,0,0),width=max(3,round(width)),joint='curve')
result['context']=layers
result['context_fields']='XZ polygon rings and streets [OSM id, width, XZ points]'
save('web/guia.json',result)
print('land uses',{k:len(v) for k,v in layers.items()})
(scratch/'plan.raw').write_bytes(plan.tobytes())
