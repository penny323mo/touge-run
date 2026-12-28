"""Surrounding slopes, kept separate from the longitudinal road estimate.
Use the same Copernicus tile as GTAmo, sampling only the Guia / Mong Ha area.
"""
import hashlib
import numpy as np
import osmium
import rasterio
from scipy.ndimage import gaussian_filter, map_coordinates, median_filter
from shapely.geometry import Point, Polygon
from shapely import contains_xy

def read_coast(scratch,at):
    pbf=scratch/'macau.pbf'
    assert hashlib.sha256(pbf.read_bytes()).hexdigest()=='7b575c9d8d4b4f9d40a99b6e68c4f5bd89f06cf3ec69317525fd8128e08a25f7'
    rings={}
    class Areas(osmium.SimpleHandler):
        def area(self,area):
            if area.id not in (481867710,20533571,809338792,461152416,1287254020,1866845042):return
            for ring in area.outer_rings():
                p=Polygon([at(n.lon,n.lat) for n in ring])
                if area.id not in rings or p.area>rings[area.id].area:rings[area.id]=p
    Areas().apply_file(str(pbf),locations=True)
    assert 340000<rings[20533571].area<350000
    return rings

def heights(scratch,back,x,z,dist,j,road_y,areas):
    src=scratch/'guia.tif'
    assert hashlib.sha256(src.read_bytes()).hexdigest()=='074e13244e6da6745bcf76150fdc6e06f774140a7aac796785922fce962eacbb'
    with rasterio.open(src) as ds:
        assert ds.width==ds.height==3600 and ds.crs.to_epsg()==4326
        lon,lat=back(x,z)
        dsm=ds.read(1)
        # Suppress single roof spikes. A surface model is never the height
        # of the tarmac, particularly in the street canyons of the peninsula.
        surface=map_coordinates(dsm,[(23-lat)*3600,(lon-113)*3600],order=1)
    surface=np.minimum(surface,median_filter(surface,size=9)+7)
    # Apply the DSM only to hills, not hotel roofs or the driving surface.
    ridge=areas[1866845042].buffer(88)
    hospital=areas[481867710].buffer(38)
    spur=areas[1287254020].buffer(50)
    mask=contains_xy(ridge,x,z) | contains_xy(spur,x,z)
    terrace=contains_xy(hospital,x,z)
    east=contains_xy(spur,x,z)
    weight=gaussian_filter(mask.astype(float),2.7)
    terrace_weight=gaussian_filter(terrace.astype(float),2.0)
    high=np.minimum(np.where(east,48.1,90),np.maximum(surface-5,2.4))
    for cx,cz,peak,fall in [(4,-849,90,.39),(876,-1328,48.1,.48)]:
        high=np.maximum(high,peak-fall*np.hypot(x-cx,z-cz))
    low=2.4+np.maximum(0,road_y-3.3)*np.clip((87-dist)/71,0,1)
    downhill=(j>1170)&(j<1950)&(weight<.25)
    low=np.where(downhill,2.4+(low-2.4)*np.clip((65-dist)/52,0,1),low)
    # Use the hospital precinct as a raised terrace. Keep its roof out
    # of the road profile and the urban paving out of the wooded mask.
    low=low*(1-terrace_weight)+np.clip(surface-9,9,36)*terrace_weight
    hill=gaussian_filter(low*(1-weight)+high*weight,1.0)
    # Grade the roadside cut. Do not allow the height field to pierce the
    # ribbon even at a tight switchback or a strongly varying altitude.
    blend=np.clip((dist-10)/31,0,1)
    ground=(road_y-1.18)*(1-blend)+hill*blend
    ground=np.minimum(ground,road_y-.82+np.maximum(dist-14,0)*.92)
    water=contains_xy(areas[20533571],x,z)
    ground[water]=2.65
    return ground,weight
