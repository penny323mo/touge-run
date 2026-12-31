"""Fetch only the CityGML building members needed by the C1 backdrop."""
import argparse
from pathlib import Path
import hashlib
import json
import sys
import time
import zlib

import numpy as np
import pyproj
import requests
import shapely as sh

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"alignment"))
import plateau
sys.path.pop(0)

PROJECT = pyproj.Transformer.from_crs(6668,6677,always_xy=True).transform
ORIGIN = np.array([-7062.64212, -38497.32124])


def local(lat, lon):
    east,north = PROJECT(lon,lat)
    return np.column_stack([east-ORIGIN[0], ORIGIN[1]-north])


def mesh_bounds(mesh):
    """JIS X 0410 tertiary cell, including meridian convergence."""
    lon = 100 + int(mesh[2:4]) + int(mesh[5])/8 + int(mesh[7])/80
    lat = int(mesh[:2])/1.5 + int(mesh[4])/12 + int(mesh[6])/120
    return sh.Polygon([PROJECT(lon+i/80,lat+j/120) for i,j in [(0,0),(1,0),(1,1),(0,1)]])


def inventory(centre, catalog):
    xy = np.loadtxt(centre,delimiter=',',skiprows=1)[:,1:3]
    ring = sh.LineString(xy)
    wanted = {}
    for ward in plateau.URL:
        for name,item in plateau.entries(ward,catalog).items():
            if not name.startswith('udx/bldg/') or not name.endswith('.gml'):
                continue
            base = Path(name).name
            distance = mesh_bounds(base[:8]).distance(ring)
            # Retain tall buildings beyond the first row of adjacent
            # blocks. Roof selection uses the actual building distance.
            if distance <= 880.:
                wanted[ward+'_'+base] = (ward,item,distance)
    # Several ward archives share the same boundary tiles byte for byte.
    unique = {}
    for key,job in sorted(wanted.items()):
        ward,item,d = job
        unique.setdefault((item.filename,item.file_size,item.CRC), (key, job))
    return dict(unique.values())


def verify(file, item):
    return file.is_file() and file.stat().st_size == item.file_size and zlib.crc32(file.read_bytes())==item.CRC


def get(centre, catalog, out):
    out.mkdir(parents=True, exist_ok=True)
    wanted = inventory(centre,catalog)
    print('members',len(wanted),'compressed MB',sum(i.compress_size for _,i,_ in wanted.values())//1000000,flush=True)
    manifest = {'urls':plateau.URL,'centre_sha256':hashlib.sha256(centre.read_bytes()).hexdigest(),'members':{}}
    for n, (key, (ward,item,d)) in enumerate(sorted(wanted.items(), key=lambda pair: (pair[1][2],pair[0]))):
        dest = out/key
        if not verify(dest,item):
            if dest.exists():
                raise ValueError(f'Failed CRC check on cached member {key}')
            for attempt in range(5):
                try:
                    dest.write_bytes(plateau.fetch(ward,item))
                    break
                except (requests.RequestException, ValueError) as err:
                    if attempt==4:
                        raise
                    print(type(err).__name__, str(err)[:120],flush=True)
                    time.sleep(2**(attempt+1))
        if not verify(dest,item):
            raise ValueError(f'Failed CRC check on {key}')
        print(n+1,key,round(d),item.file_size,flush=True)
        manifest['members'][key] = {'crc32': f'{item.CRC:08x}', 'bytes':item.file_size}
    (out/'manifest.json').write_text(json.dumps(manifest,sort_keys=True,indent=2)+'\n')


if __name__=='__main__':
    p = argparse.ArgumentParser(description=__doc__)
    for k in ('centre','catalog','out'):
        p.add_argument(k,type=Path)
    get(**vars(p.parse_args()))
