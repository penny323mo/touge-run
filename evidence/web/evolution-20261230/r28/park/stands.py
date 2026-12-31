"""Read the Guia survey, its matching Macau extract and R28 baseline captures.
Run in the supplied scratch directory. Outputs only XZ geometry and measurements.
"""
from pathlib import Path
import hashlib, json, math, os
from pyproj import Transformer
import osmium
root=Path(os.environ['ROOT'])
r28=Path(os.environ.get('R28',root/'evidence/web/evolution-20261230/r28'))
pbf=Path(os.environ['B'])/'streets/macau.pbf'
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert sha(pbf)==json.loads((root/'tools/guia/frontages.json').read_text())['sha256']
track=json.loads((root/'web/guia.json').read_text())
c,s=track['rotation']
prj=Transformer.from_crs('EPSG:4326',track['projection'],always_xy=True)
def xz(lat,lon):
 x,y=prj.transform(lon,lat)
 return [round(c*x+s*y,2),round(s*x-c*y,2)]
def box(pts):
 x,z=zip(*pts)
 return [min(x),min(z),max(x),max(z)]
ways={422413328,192182416,542097105,405596035,405596040,405596045,405596046,1418312720,
192179929,192179934,1418312718,1418312719,346900296,1215820171,192180036,
1031306886,192182414,391921279,820474487,709213448,1031306888,1031306882,
41895726,41895759,208241179,403997872,405596034,405596037,405596041,405596047,
405596050,405596051,405596052,405596054,405596057,421505279,421505296,421505302,
421505306,421505308,525050162,802357714,1031306887,1031306892,1031306893,
1339992224,1340594472,1445982402,405596039,405596044}
nodes={4212647366,5444231665,12508832804,5241286922,4077670468,12156947936}
allowed=set('name name:zh name:en amenity asset_ref building building:levels height tourism rooms addr:housenumber addr:street access highway natural surface layer level bridge tunnel incline oneway park leisure parking foot'.split())
geom={}
def save(kind,obj,pts):
 geom[kind+str(obj.id)]=dict(tags={i.k:i.v for i in obj.tags if i.k in allowed},xz=pts,bbox_xz_xz=box(pts))
class Local(osmium.SimpleHandler):
 def node(self,o):
  if o.id in nodes:save('n',o,[xz(o.location.lat,o.location.lon)])
 def way(self,o):
  if o.id in ways:save('w',o,[xz(i.location.lat,i.location.lon) for i in o.nodes])
Local().apply_file(str(pbf),locations=True)
assert set(geom)=={'w'+str(i)for i in ways}|{'n'+str(i)for i in nodes}
lots={}
for i,y,h,src,ring in track['lots']:
 if i not in ways:continue
 lots[i]=ring,y,h
 geom['w'+str(i)]['game']=dict(base_y=y,height=h,source=src,ring=ring)
for i,w,pts in track['context']['streets']:
 if i in ways:geom['w'+str(i)]['game_road_width']=w
locations={'02':[22.189031,113.545158],'09':[22.189417,113.545656],'17':[22.189744,113.546639],'18':[22.189856,113.546867],'2025-GP-bus-inconsistent':[22.188475,113.544389]}
photos={k:dict(lat_lon=p,xz=xz(*p))for k,p in locations.items()}
# ChaseCamera defaults for the zero-speed horizontal 844 x 390 previews.
# Heading is the nearest route sample. No depth-buffer, texture, or UI visibility is inferred.
F=195/math.tan(math.radians(29))
pitch=math.atan2(2.65-.75,5.8+6.8)
def project(pc,a,ring,y,h):
 fx,fz=-math.sin(a),-math.cos(a)
 out=[]
 for x,z in ring:
  dx=x-pc[0]+fx*5.8
  dz=z-pc[2]+fz*5.8
  lateral=-fz*dx+fx*dz
  along=fx*dx+fz*dz
  for v in (y,y+h):
   up=v-pc[1]-2.65
   depth=along*math.cos(pitch)-up*math.sin(pitch)
   if depth<.10:continue
   out.append([round(422+F*lateral/depth),round(195-F*(up*math.cos(pitch)+along*math.sin(pitch))/depth)])
 return box(out) if out else None
cases={'frontDay':[192179929,1418312720,405596045],'goldDay':[192179929,1418312720,405596045,405596046],
 'kamDay':[192179929,405596046,405596045,421505296,1031306886],
 'courtDay':[192179929,405596046,405596045,421505296],
 'standDay':[405596045],'brakeDay':[405596045,405596040,405596035],
 'turnDay':[422413328,405596040,405596035,346900296,208241179,41895759,403997872],'backDay':[1418312720,421505296]}
sites=json.loads((r28/'recipe/sites.json').read_text())
captures={}
for key,ids in cases.items():
 pc=json.loads((r28/'base'/(key+'.json')).read_text())['a']['pos']
 pt=min(track['samples'],key=lambda v:(pc[0]-v[0])**2+(pc[2]-v[2])**2)
 a=pt[4]+(math.pi if key.startswith('back') else 0)
 pp={}
 for i in ids:
  # For a linear way, display only the ground trace (constant local Y estimate).
  ring,y,h=lots.get(i,(geom['w'+str(i)]['xz'],pc[1]-.35,0))
  pp[i]=project(pc,a,ring,y,h)
 captures[key]=dict(site=sites[key][1],direction='reverse' if key.startswith('back') else 'lap',car_xyz=pc,bbox_xy_xy=pp)
 print(key,pp)
out=dict(map_credit='© OpenStreetMap contributors, ODbL 1.0 https://www.openstreetmap.org/copyright',map_sha256=sha(pbf),guia_sha256=sha(root/'web/guia.json'),photos=photos,captures=captures,geometry=geom)
Path('stands.json').write_text(json.dumps(out,ensure_ascii=False,sort_keys=True,separators=(',',':'))+'\n')
