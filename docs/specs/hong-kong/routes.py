"""Process the separately attributed Transport Department centrelines. WGS84 tile units only for display."""
import json,math,hashlib
from pathlib import Path
from pyproj import Transformer
from shapely.geometry import LineString
home=Path(__file__).resolve().parent
def read(name):
    return json.loads((home/'data'/name).read_bytes())
to84=Transformer.from_crs(2326,4326,always_xy=True)
def tile(x,y,z):
    lon,lat=to84.transform(x,y)
    return (lon+180)/360*2**z,(1-math.asinh(math.tan(math.radians(lat)))/math.pi)*2**(z-1)
def routes():
    for name in ('harbour_underpass','harbour_surface','east_short','central','peak','twisk','brides-pool-road','tolo-highway'):
        closed=name in ('harbour_underpass','harbour_surface','east_short')
        edges=[]
        if closed:
            obj=read(name+'.geojson')
            for e in obj['features']:
                p=e['properties']
                edges.append((p['s0_m'],p['name_zh'],p['route_id'],p['elevation_level'],e['geometry']['coordinates']))
            length=obj['dist_m']
        else:
            obj=read(name+'_drawing_2326.json')
            assert not obj['restricted_turn_matches']
            for e in obj['edges']:
                p=e['attributes']
                n=p['STREET_CNAME'] or '接駁路'
                if n=='–９９': n='接駁路'
                edges.append((e['s_m'],n,p['ROUTE_ID'],p['ELEVATION'],e['xy2326']))
            length=obj['shape_length_m']
        assert all(math.dist(a[-1][-1],b[-1][0])<.002 for a,b in zip(edges,edges[1:]))
        if closed: assert edges[0][-1][0]==edges[-1][-1][-1]
        line=LineString([p for e in edges for p in e[-1]])
        assert abs(line.length-length)<.6
        yield name,edges,length,line
ZOOM={'tst':17,'central':16,'peak':15,'twisk':15,'tolo-highway':14,'brides-pool-road':15}
def grid():
    zones={}
    for name,edges,length,line in routes():
        zone=name if name in ZOOM else 'tst'
        z=ZOOM[zone]
        coords=[tile(x,y,z) for x,y in line.coords]
        xs,ys=zip(*coords)
        if zone not in zones: zones[zone]=[]
        zones[zone].extend(coords)
    for zone,points in zones.items():
        xs,ys=zip(*points)
        z=ZOOM[zone]
        bounds=[min(xs)-.38,min(ys)-.42,max(xs)+.38,max(ys)+.42]
        yield zone,z,bounds,[(i,j) for j in range(math.floor(bounds[1]), math.ceil(bounds[3])) for i in range(math.floor(bounds[0]),math.ceil(bounds[2]))]
if __name__=='__main__':
    for n,e,l,s in routes(): print(n,len(e),l,s.length)
    for n,z,b,t in grid():print(n,z,b,len(t))
