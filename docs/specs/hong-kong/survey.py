"""Independent context checks, not a driving surface or a source of navigation instructions.
Use: python3 survey.py <external directory containing hk.osm.pbf and dtm.zip>.
Reads only data files and the already selected official XY paths. Outputs aggregated measurements.
"""
from collections import defaultdict
from bisect import bisect_right
from statistics import median
from pathlib import Path
import hashlib,json,math,sys,zipfile
import osmium
from pyproj import Transformer
from shapely import STRtree
from shapely.geometry import LineString,Point
from routes import routes,home,read
folder=Path(sys.argv[1])
pbf=folder/'hk.osm.pbf'
dtm=folder/'dtm.zip'
def digest(file):
    h=hashlib.sha256()
    with file.open('rb') as stream:
        for block in iter(lambda:stream.read(1024*1024),b''):
            h.update(block)
    return h.hexdigest()
sources=[
    dict(credit='© OpenStreetMap contributors, ODbL 1.0', licence='https://www.openstreetmap.org/copyright',
         url='https://download.geofabrik.de/asia/china/hong-kong/hong-kong-latest.osm.pbf',snapshot='2026-12-29T21:22:51Z',sha256=digest(pbf)),
    dict(credit='Lands Department, The Government of the Hong Kong Special Administrative Region, Digital Terrain Model, 5 m',
         licence='https://www.landsd.gov.hk/en/spatial-data/open-data/kf_dtm.html',
         url='https://www.landsd.gov.hk/landsd_psi_data/SMO/data/Whole_HK_DTM_5m.zip',sha256=digest(dtm)),
    dict(credit='Road and footway data © HKSAR Government, Transport Department, Lands Department and relevant organisations, via Common Spatial Data Infrastructure (CSDI) Portal',
         licence='https://portal.csdi.gov.hk/csdi-webpage/doc/TNC')]
alignments=list(routes())
want=set()
for name,edges,d,line in alignments:
    for x in range(0,int(d)+1,10):
        pt=line.interpolate(x)
        row=round((848000-pt.y)/5)
        col=round((pt.x-800000)/5)
        want.add((row,col))
def grid_values():
    lookup=defaultdict(list)
    for i,j in want:lookup[i].append(j)
    cells={}
    with zipfile.ZipFile(dtm) as z,z.open('Whole_HK_DTM_5m.asc') as stream:
        header={a.decode():float(b) for a,b in (stream.readline().split() for _ in range(6))}
        assert header==dict(ncols=12751,nrows=9601,xllcorner=799997.5,yllcorner=799997.5,cellsize=5,NODATA_value=-9999)
        for index,row in enumerate(stream):
            if index not in lookup:continue
            values=row.split()
            assert len(values)==12751
            for col in lookup[index]:
                cells[index,col]=float(values[col])
    assert len(cells)==len(want)
    return cells
terrain=grid_values()
print('sampled grid cells',len(terrain),flush=True)
# Only include motor roads, excluding ramps tagged purely for pedestrians/cycles.
names=set('motorway trunk primary secondary tertiary unclassified residential living_street service road'.split())
names.update(x+'_link' for x in ('motorway','trunk','primary','secondary','tertiary'))
project=Transformer.from_crs(4326,2326,always_xy=True)
streets=[]
class Roads(osmium.SimpleHandler):
    def way(self,way):
        if way.tags.get('highway') not in names or way.tags.get('area')=='yes':return
        pts=[(n.lon,n.lat) for n in way.nodes if n.location.valid()]
        if len(pts)<2:return
        x,y=project.transform(*zip(*pts))
        streets.append(LineString(zip(x,y)))
Roads().apply_file(str(pbf),locations=True,idx='flex_mem')
tree=STRtree(streets)
print('independent road lines',len(streets),flush=True)
anchors={**read('footway_checks.json'),**read('north_footways.json')}
report=dict(sources=sources,description='10 m samples. Nearest other road is a check for XY support only. Never infer road legality, direction, deck height or lane width. 5 m grid cell centre nearest to 10 m XY. 90 m neighbourhood median every 100 m, only ground-layer roads outside Tsim Sha Tsui, Central and Tolo. No interpolation across underpasses. Outdoor same-street footways are separate samples.',routes={})
for name,edges,d,line in alignments:
    streetdist=[];ground={};sections=[e[0] for e in edges]
    for x in range(0,int(d)+1,10):
        pt=line.interpolate(x)
        idx=int(tree.nearest(pt))
        streetdist.append(pt.distance(streets[idx]))
        if edges[bisect_right(sections,x)-1][3]==0:
            z=terrain[round((848000-pt.y)/5),round((pt.x-800000)/5)]
            if z!=-9999: ground[x]=z
    def smoothed(x):
        values=[ground[y] for y in range(x-40,x+41,10) if y in ground]
        return median(values) if len(values)>=5 else None
    terrain_series=[]
    if name in ('peak','twisk','brides-pool-road'):
        terrain_series=[[i,smoothed(i)] for i in range(0,int(d)+1,100) if i in ground and smoothed(i)!=None]
    foot=[[r['s_m'],r['footway_proxy']['footway_z_m']] for r in anchors.get(name,[]) if r['footway_proxy']]
    differences=[]
    for meters,z in foot:
        dt=smoothed(round(meters/10)*10)
        if dt is not None and terrain_series:differences.append(abs(z-dt))
    gaps=[];start=None
    for i,v in enumerate(streetdist+[0]):
        if v>20 and start is None:start=i
        if v<=20 and start is not None:
            gaps.append([start*10,(i-1)*10]);start=None
    q=lambda r:round(sorted(streetdist)[math.ceil(r*len(streetdist))-1],2)
    row=dict(samples=len(streetdist),distance_to_osm_m=dict(p50=q(.5),p95=q(.95),max=q(1),over20m=gaps),
             ground_context=terrain_series,footway_proxy=foot,median_abs_difference_m=round(median(differences),1) if differences else None)
    report['routes'][name]=row
    print(name,len(streetdist),q(.5),q(.95),q(1),gaps[:3],max(terrain_series,key=lambda a:a[1],default=None),row['median_abs_difference_m'])
(home/'data/survey.json').write_text(json.dumps(report,ensure_ascii=False,separators=(',',':'))+'\n')
